#!/usr/bin/env bash
export PATH="/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
export LC_ALL=C

APP_NAME="${APP_NAME:-agent-leak-app-x86}"
APP_PORT="${AGENT_PORT:-15034}"
LOG_DIR="${AGENT_LOG_DIR:-/home/agentuser/agent/logs}"
LOG_FILE="${LOG_DIR}/monitor.log"
MAX_LOG_SIZE=$((10 * 1024 * 1024))
MAX_LOG_FILES=10

mkdir -p "${LOG_DIR}"

echo "===== SYSTEM MONITOR RESULT ====="
echo ""
echo "[HEALTH CHECK]"

# 1. Health Check - 프로세스 실행 확인 (실패 시 exit 1)
# 주의: agent-leak-app-x86은 부모 로더(약 2MB)가 실제 자식 워커 프로세스를 띄우는 구조이므로
# head -n 1(부모) 대신 tail -n 1(실제 자식 워커)을 선택해야 RSS/CPU/스레드 변화가 정확히 측정됩니다.
APP_PID=$(pgrep -f "${APP_NAME}" | tail -n 1)
if [ -z "${APP_PID}" ]; then
    echo "Checking process '${APP_NAME}'... [FAIL] (Process not running)"
    exit 1
fi
echo "Checking process '${APP_NAME}'... [OK] (PID: ${APP_PID})"

# 2. Health Check - TCP 포트 LISTEN 상태 확인 (실패 시 exit 1)
if ! ss -tuln | awk '{print $5}' | grep -Eq "(^|:)${APP_PORT}$"; then
    echo "Checking port ${APP_PORT}... [FAIL] (Port ${APP_PORT} is not LISTENING)"
    exit 1
fi
echo "Checking port ${APP_PORT}... [OK]"

# 3. 방화벽(UFW 또는 firewalld) 활성화 상태 점검 (비활성 시 WARNING만 출력)
FW_STATUS="inactive"
if command -v ufw >/dev/null 2>&1; then
    if sudo -n ufw status 2>/dev/null | grep -q "Status: active"; then
        FW_STATUS="active"
    elif [ -r /etc/ufw/ufw.conf ] && grep -q "^ENABLED=yes" /etc/ufw/ufw.conf; then
        FW_STATUS="active"
    fi
elif command -v firewall-cmd >/dev/null 2>&1; then
    if firewall-cmd --state 2>/dev/null | grep -q "running"; then
        FW_STATUS="active"
    fi
fi

if [ "${FW_STATUS}" != "active" ]; then
    echo "[WARNING] Firewall (UFW/firewalld) is ${FW_STATUS}!"
fi

# 프로세스 CPU 누적 틱(utime + stime) 조회 헬퍼
# comm 필드에 공백이나 괄호가 포함될 수 있으므로 마지막 ')' 이후부터 필드 계산 ($12=utime, $13=stime)
get_proc_cpu_ticks() {
    local pid="$1"
    if [ ! -r "/proc/${pid}/stat" ]; then
        return 1
    fi
    awk '{ sub(/^.*\) /, ""); print $12 + $13 }' "/proc/${pid}/stat" 2>/dev/null
}

# 4. 시스템 전체 및 대상 프로세스 순간 CPU 자원 수집 (0.5초 차분, top과 동일한 1코어=100% 기준)
NUM_CPUS=$(grep -c '^cpu[0-9]' /proc/stat 2>/dev/null || echo 1)
[ "${NUM_CPUS}" -lt 1 ] 2>/dev/null && NUM_CPUS=1

PROC_TICKS1=$(get_proc_cpu_ticks "${APP_PID}")
if [ -z "${PROC_TICKS1}" ]; then
    echo "[FAIL] Target process ${APP_PID} exited during measurement."
    exit 1
fi

read -r _ u1 n1 s1 i1 w1 irq1 sirq1 st1 _ < /proc/stat
sleep 0.5
read -r _ u2 n2 s2 i2 w2 irq2 sirq2 st2 _ < /proc/stat

PROC_TICKS2=$(get_proc_cpu_ticks "${APP_PID}")
if [ -z "${PROC_TICKS2}" ]; then
    echo "[FAIL] Target process ${APP_PID} exited during measurement."
    exit 1
fi

TOTAL1=$((u1 + n1 + s1 + i1 + w1 + irq1 + sirq1 + st1))
TOTAL2=$((u2 + n2 + s2 + i2 + w2 + irq2 + sirq2 + st2))
IDLE1=$((i1 + w1))
IDLE2=$((i2 + w2))

DIFF_TOTAL=$((TOTAL2 - TOTAL1))
DIFF_IDLE=$((IDLE2 - IDLE1))
DIFF_PROC=$((PROC_TICKS2 - PROC_TICKS1))

if [ "${DIFF_TOTAL}" -gt 0 ]; then
    SYS_CPU=$(awk -v dt="${DIFF_TOTAL}" -v di="${DIFF_IDLE}" 'BEGIN { printf "%.1f", ((dt - di) / dt) * 100 }')
else
    SYS_CPU="0.0"
fi

if [ "${DIFF_TOTAL}" -gt 0 ] && [ "${DIFF_PROC}" -ge 0 ]; then
    PROC_CPU=$(awk -v dp="${DIFF_PROC}" -v dt="${DIFF_TOTAL}" -v nc="${NUM_CPUS}" 'BEGIN { printf "%.1f", (dp * nc / dt) * 100 }')
else
    PROC_CPU="0.0"
fi

SYS_MEM=$(free | awk '/^Mem:/ { printf "%.1f", ($3 / $2) * 100 }')
DISK_USED=$(df -P / | awk 'NR==2 { gsub(/%/, "", $5); print $5 }')

# 5. 대상 프로세스(agent-leak-app) 전용 MEM, 물리메모리(RSS MB), 스레드 수(NLWP) 수집
PROC_STATS=$(ps -p "${APP_PID}" -o %mem=,rss=,nlwp= 2>/dev/null)
if [ -z "${PROC_STATS}" ]; then
    echo "[FAIL] Target process ${APP_PID} exited during measurement."
    exit 1
fi

PROC_MEM=$(echo "${PROC_STATS}" | awk '{ printf "%.1f", $1 }')
PROC_RSS_MB=$(echo "${PROC_STATS}" | awk '{ printf "%.1f", $2 / 1024 }')
PROC_THREADS=$(echo "${PROC_STATS}" | awk '{ print $3 }')

echo ""
echo "[RESOURCE MONITORING]"
echo "System CPU : ${SYS_CPU}% | System MEM : ${SYS_MEM}% | DISK Used : ${DISK_USED}%"
echo "Process CPU: ${PROC_CPU}% | Process MEM: ${PROC_MEM}% | Process RSS: ${PROC_RSS_MB} MB | Threads: ${PROC_THREADS}"
echo ""

# 6. 임계값 경고 (예시 기준: 프로세스 CPU > 80%, 시스템 MEM > 80%, DISK > 80%)
if awk -v cpu="${PROC_CPU}" 'BEGIN { exit !(cpu > 80.0) }'; then
    echo "[WARNING] Process CPU threshold exceeded (${PROC_CPU}% > 80%)"
fi

if awk -v mem="${SYS_MEM}" 'BEGIN { exit !(mem > 80.0) }'; then
    echo "[WARNING] System MEM threshold exceeded (${SYS_MEM}% > 80%)"
fi

if [ "${DISK_USED}" -gt 80 ]; then
    echo "[WARNING] DISK_USED threshold exceeded (${DISK_USED}% > 80%)"
fi

# 7. 로그 파일 용량 관리 (최대 10MB / 최대 10개 파일 유지)
rotate_logs() {
    if [ -f "${LOG_FILE}" ]; then
        CURRENT_SIZE=$(stat -c%s "${LOG_FILE}" 2>/dev/null || wc -c < "${LOG_FILE}")
        if [ "${CURRENT_SIZE}" -ge "${MAX_LOG_SIZE}" ]; then
            MAX_ROTATE=$((MAX_LOG_FILES - 1))
            [ -f "${LOG_FILE}.${MAX_ROTATE}" ] && rm -f "${LOG_FILE}.${MAX_ROTATE}"
            for ((i = MAX_ROTATE - 1; i >= 1; i--)); do
                if [ -f "${LOG_FILE}.${i}" ]; then
                    mv "${LOG_FILE}.${i}" "${LOG_FILE}.$((i + 1))"
                fi
            done
            mv "${LOG_FILE}" "${LOG_FILE}.1"
        fi
    fi
}

rotate_logs

# 8. 로그 기록 (타임스탬프, PID, 프로세스 CPU/MEM/RSS, 스레드 수, 디스크)
TIMESTAMP=$(date "+%Y-%m-%d %H:%M:%S")
LOG_LINE="[${TIMESTAMP}] PID:${APP_PID} CPU:${PROC_CPU}% MEM:${PROC_MEM}% RSS:${PROC_RSS_MB}MB THR:${PROC_THREADS} DISK:${DISK_USED}% FW:${FW_STATUS}"

echo "${LOG_LINE}" >> "${LOG_FILE}"
chmod 660 "${LOG_FILE}" 2>/dev/null || true

# 9. 누적 로그 기반 통계 출력
if [ -f "${LOG_FILE}" ]; then
    echo ""
    awk '
    {
        ts = substr($1, 2) " " substr($2, 1, 8)
        cpu = $4; sub(/CPU:/, "", cpu); sub(/%/, "", cpu); cpu += 0
        mem = $5; sub(/MEM:/, "", mem); sub(/%/, "", mem); mem += 0
        rss = $6; sub(/RSS:/, "", rss); sub(/MB/, "", rss); rss += 0

        count++
        cpu_sum += cpu
        mem_sum += mem
        rss_sum += rss

        if (count == 1 || cpu > cpu_max) { cpu_max = cpu; cpu_max_ts = ts }
        if (count == 1 || cpu < cpu_min) { cpu_min = cpu; cpu_min_ts = ts }
        if (count == 1 || rss > rss_max) { rss_max = rss; rss_max_ts = ts }
        if (count == 1 || rss < rss_min) { rss_min = rss; rss_min_ts = ts }
    }
    END {
        if (count > 0) {
            printf "====== STATISTICS REPORT ======\n"
            printf "[Process CPU]\n"
            printf "Average : %.1f%%\n", cpu_sum / count
            printf "Maximum : %.1f%% at %s\n", cpu_max, cpu_max_ts
            printf "Minimum : %.1f%% at %s\n", cpu_min, cpu_min_ts
            printf "[Process RSS (Physical Memory)]\n"
            printf "Average : %.1f MB\n", rss_sum / count
            printf "Maximum : %.1f MB at %s\n", rss_max, rss_max_ts
            printf "Minimum : %.1f MB at %s\n", rss_min, rss_min_ts
            printf "[Samples]\n"
            printf "Data Points: %d samples\n", count
        }
    }' "${LOG_FILE}"
fi

echo ""
echo "[INFO] Log appended: ${LOG_FILE}"