# Codyssey-B4-2: 시스템 장애 분석 및 트러블슈팅 리포트

`agent-leak-app-x86` 실행 환경에서 발생하는 3대 시스템 장애(**OOM Crash**, **CPU 과점유**, **Deadlock**)를 재현하고, 관제 스크립트·시스템 도구·애플리케이션 로그를 근거로 원인을 규명해 조치 결과를 GitHub Issue 형식으로 정리한 보고서입니다.

## 실행 환경 및 산출물

- **실행 환경**: Ubuntu 22.04 Docker 컨테이너(`b4-2`), 일반 사용자 `agentuser` (`uid=1000`), 바이너리 `agent-leak-app-x86`
- **관제 스크립트 개선**: [`monitor.sh`](monitor.sh) — `agent-leak-app-x86` 자식 워커 PID 타깃팅, 로그 경로 `$AGENT_LOG_DIR` 연동, `0.5초` `/proc/<pid>/stat` 차분 기반 순간 `Process CPU` 측정, 물리 메모리(`RSS`, MB)·스레드 수(`NLWP`) 수집
- **관련 디렉터리**: 환경변수 설정 [`env/`](env/) · 수집 로그 및 진단 출력 [`logs/`](logs/)

### 전체 결과 요약

| 장애 유형 | Before (장애 재현) | After (조치 및 검증) |
| --- | --- | --- |
| **OOM Crash** | `MEMORY_LIMIT=128MB` → 약 `17.3초` 만에 `MemoryGuard` 강제 종료 (`150MB >= 128MB`) | `MEMORY_LIMIT=256MB` → 생존 시간 약 `32.6초`(약 `1.9배` 증가, `275MB >= 256MB`) |
| **CPU Latency** | `CPU_MAX_OCCUPY=70%` → 약 `33.3초` 만에 `CPU Threshold Violated! (54.79%)` 종료 | `50%`(`87초+`), `30%`(`96초+`) → Cooldown 반복하며 종료 없이 정상 생존 |
| **Deadlock** | `MULTI_THREAD_ENABLE=true` → 약 `9.1초` 후 `BLOCKED`·`futex_wait` 무응답(Hang) | `MULTI_THREAD_ENABLE=false` → `[Healthy System Monitoring]` 정상 진행 |

---

## Issue #1: `[Bug] OOM Crash - 메모리 누수로 인한 MemoryGuard 강제 종료`

### 1. Description (현상 설명)
- `MEMORY_LIMIT=128MB`([`env/.env.oom_128`](env/.env.oom_128)) 환경에서 `agent-leak-app-x86` 실행 후 약 `17.3초` 만에 `[CRITICAL] [MemoryGuard]` 로그와 함께 프로세스가 강제 종료됨.
- 힙 메모리와 OS 물리 메모리(`RSS`)가 해제 없이 `3초` 간격으로 `25MB`씩 선형 상승하는 현상이 관측됨.

### 2. Evidence & Logs (증거 자료)

**`monitor.sh` 관제 로그 발췌** — [`logs/monitor_oom_128.log`](logs/monitor_oom_128.log) (PID `806` 구간)

```text
[2026-12-21 05:22:40] PID:806 CPU:4.5% MEM:0.2% RSS:42.4MB THR:1 DISK:1% FW:inactive
[2026-12-21 05:22:44] PID:806 CPU:2.0% MEM:0.4% RSS:67.4MB THR:1 DISK:1% FW:inactive
[2026-12-21 05:22:47] PID:806 CPU:1.7% MEM:0.5% RSS:92.4MB THR:1 DISK:1% FW:inactive
[2026-12-21 05:22:51] PID:806 CPU:1.6% MEM:0.7% RSS:117.4MB THR:1 DISK:1% FW:inactive
[2026-12-21 05:22:54] PID:806 CPU:1.5% MEM:0.8% RSS:142.5MB THR:1 DISK:1% FW:inactive
```

**애플리케이션 로그 발췌** — [`logs/app_oom_128.log`](logs/app_oom_128.log)

```text
2026-12-21 05:22:38,295 [INFO] Agent listening at port 15034
2026-12-21 05:22:40,345 [INFO] [MemoryWorker] Current Heap: 25MB
...
2026-12-21 05:22:52,562 [INFO] [MemoryWorker] Current Heap: 125MB
2026-12-21 05:22:55,616 [INFO] [MemoryWorker] Current Heap: 150MB
2026-12-21 05:22:55,616 [CRITICAL] [MemoryGuard] Memory limit exceeded (150MB >= 128MB) / (Recommend Over 256MB)
2026-12-21 05:22:55,616 [CRITICAL] [MemoryGuard] Self-terminating process 806 to prevent system instability.
```

### 3. Root Cause Analysis (원인 분석)
- 워커가 주기적으로 할당한 힙(Heap) 메모리(`25MB`/3초)를 해제하지 않아 프로세스의 물리 메모리(`RSS`)가 선형적으로 누적되는 메모리 누수(Memory Leak) 구조임.
- 할당량이 설정된 `MEMORY_LIMIT`(`128MB`)을 초과하자 시스템 전체 OOM 및 불안정을 막기 위해 내부 `MemoryGuard` 정책이 프로세스를 자가 종료시킴.

### 4. Workaround & Verification (조치 및 검증)
- **조치**: `MEMORY_LIMIT`을 `128MB`([`env/.env.oom_128`](env/.env.oom_128))에서 `256MB`([`env/.env.oom_256`](env/.env.oom_256))로 상향 조정 후 재실행.

| 구분 | 설정 | Heap 변화 | 최대 RSS (`monitor.sh`) | 생존 시간 | 종료 로그 |
| --- | --- | --- | --- | --- | --- |
| **Before** | `128MB` | `25MB → 150MB` | `42.4MB → 142.5MB` | 약 `17.3초` | `Memory limit exceeded (150MB >= 128MB)` / PID `806` |
| **After** | `256MB` | `25MB → 275MB` | `42.7MB → 267.7MB` | 약 `32.6초` (**약 1.9배**) | `Memory limit exceeded (275MB >= 256MB)` / PID `1025` |

- **검증 로그**: [`logs/app_oom_256.log`](logs/app_oom_256.log), [`logs/monitor_oom_256.log`](logs/monitor_oom_256.log)
- **근본 해결 제안**: 환경변수 상향은 임시 조치이므로, 코드 내에서 누적되는 객체·캐시의 참조를 주기적으로 해제하고 상한(TTL/최대 크기)을 적용해야 함.

---

## Issue #2: `[Bug] CPU Latency - CPU 과점유 임계치 위반에 의한 Watchdog 프로세스 종료`

### 1. Description (현상 설명)
- `CPU_MAX_OCCUPY=70`([`env/.env.cpu_70`](env/.env.cpu_70)) 설정 시 초기 점검에서 `[ WARNING: Recommend Under 50% ]`가 출력된 뒤 CPU 부하가 `5.00%`에서 `54.79%`까지 상승함.
- 실행 약 `33.3초` 시점에 `[CRITICAL] [CpuWorker] CPU Threshold Violated! (54.79%).` 로그와 함께 보호 종료됨.

### 2. Evidence & Logs (증거 자료)

**애플리케이션 로그 발췌** — [`logs/app_cpu_70.log`](logs/app_cpu_70.log)

```text
 [ CPU    ] Limit: 70%  		[ WARNING: Recommend Under 50% ]
...
2026-12-27 06:52:24,784 [INFO] [CpuWorker] Started. Maximum CPU Limit: 70%
2026-12-27 06:52:24,784 [INFO] [CpuWorker] Current Load: 5.00%
...
2026-12-27 06:52:52,855 [INFO] [CpuWorker] Current Load: 47.80%
2026-12-27 06:52:55,970 [INFO] [CpuWorker] Current Load: 54.79%
2026-12-27 06:52:56,072 [CRITICAL] [CpuWorker] CPU Threshold Violated! (54.79%).
```

**관제 로그 및 `top` 배치 출력 발췌** — [`logs/monitor_cpu_70.log`](logs/monitor_cpu_70.log), [`logs/top_cpu_70.txt`](logs/top_cpu_70.txt)

```text
# monitor_cpu_70.log (초반 / 종료 직전)
[2026-12-27 06:52:24] PID:5613 CPU:0.0% MEM:0.1% RSS:17.7MB THR:1 DISK:1% FW:inactive
[2026-12-27 06:52:55] PID:5613 CPU:0.0% MEM:0.1% RSS:17.7MB THR:1 DISK:1% FW:inactive

# top -b -n 6 -d 2 -p 6713 (일부 발췌)
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   6713 agentus+  30  10   23732  18036   9448 S   1.0   0.1   0:00.07 agent-l+
   6713 agentus+  30  10   23732  18036   9448 S   1.0   0.1   0:00.09 agent-l+
```

> ※ `monitor.sh`·`top`에서 OS 실측 `%CPU`가 `0.0%~1.0%`로 낮게 관측되는 이유는 테스트 바이너리가 실제 코어 연산을 점유하는 대신 내부 부하 수치를 시뮬레이션하기 때문이며, 실제 부하 추이는 `[CpuWorker] Current Load` 로그로 확인됨.

### 3. Root Cause Analysis (원인 분석)
- 단일 프로세스의 CPU 점유율이 커지면 OS 시분할 스케줄러에서 다른 프로세스의 응답 지연(Latency)과 기아 현상이 발생함.
- `CPU_MAX_OCCUPY=70%`는 권장 기준(`50% 이하`)을 초과한 설정으로, 부하가 상승해 `54.79%`에 도달하자 과점유 방지 정책(Watchdog)이 시스템 응답성 보호를 위해 프로세스를 중단시킴.

### 4. Workaround & Verification (조치 및 검증)
- **조치**: `CPU_MAX_OCCUPY`를 `70%`에서 `50%`([`env/.env.cpu_50`](env/.env.cpu_50)) 및 `30%`([`env/.env.cpu_30`](env/.env.cpu_30))로 하향 조정해 비교.

| 구분 | 설정 | 시나리오 | 관측 부하 추이 | 생존 시간 | 결과 |
| --- | --- | --- | --- | --- | --- |
| **Before** | `70%` | CPU 과점유 | `5.00% → 54.79%` | 약 `33.3초` | `CPU Threshold Violated! (54.79%)` 종료 |
| **After 1** | `50%` | Healthy System Monitoring | `5.00% → 50.00% Peak → 5.00% Cooldown` 반복 | `87초+` | 종료 없이 안정 유지 |
| **After 2** | `30%` | Healthy System Monitoring | `5.00% → 30.00% Peak → 5.00% Cooldown` 반복 | `96초+` | 종료 없이 안정 유지 |

- **검증 로그**: [`logs/app_cpu_50.log`](logs/app_cpu_50.log), [`logs/monitor_cpu_50.log`](logs/monitor_cpu_50.log), [`logs/app_cpu_30.log`](logs/app_cpu_30.log), [`logs/monitor_cpu_30.log`](logs/monitor_cpu_30.log)
- **근본 해결 제안**: 운영 환경에서는 프로세스 CPU 사용률 상한(cgroups/컨테이너 quota) 설정과 비정상 루프·연산 병목 최적화를 병행해야 함.

---

## Issue #3: `[Bug] Deadlock - 멀티스레드 락 순환 대기로 인한 프로세스 무응답(Hang)`

### 1. Description (현상 설명)
- `MULTI_THREAD_ENABLE=true`([`env/.env.deadlock_before`](env/.env.deadlock_before), `CPU_MAX_OCCUPY=30%`)로 실행 시 약 `9.1초` 후 두 워커 스레드가 서로의 자원을 대기(`BLOCKED`)하며 로그 출력이 완전히 멈춤.
- 프로세스는 종료되지 않고 PID가 유지되지만 모든 스레드의 CPU 사용률이 `0.0%`로 고정된 무응답(Hang) 상태가 지속됨.

### 2. Evidence & Logs (증거 자료)

**애플리케이션 마지막 로그 발췌** — [`logs/app_deadlock_before.log`](logs/app_deadlock_before.log)

```text
2026-12-27 07:31:21,058 [INFO] [AgentWorker][Worker-Thread-1] LOCK ACQUIRED: [Shared_Memory_A]. (Holding...)
2026-12-27 07:31:21,059 [INFO] [AgentWorker][Worker-Thread-2] LOCK ACQUIRED: [Socket_Pool_B]. (Holding...)
2026-12-27 07:31:23,072 [INFO] [AgentWorker][Worker-Thread-2] Need resource [Shared_Memory_A] to write logs.
2026-12-27 07:31:23,072 [INFO] [AgentWorker][Worker-Thread-1] Need resource [Socket_Pool_B] to finish job.
2026-12-27 07:31:23,073 [INFO] [AgentWorker][Worker-Thread-1] WAITING for [Socket_Pool_B]... (Status: BLOCKED)
2026-12-27 07:31:23,072 [INFO] [AgentWorker][Worker-Thread-2] WAITING for [Shared_Memory_A]... (Status: BLOCKED)
```

**시스템 진단 도구 출력 발췌** — [`logs/diag_deadlock_before.txt`](logs/diag_deadlock_before.txt)

```text
=== 1) ps -ef ===
agentus+    6719    6701  0 07:50 ?        00:00:00 ./agent-leak-app-x86
agentus+    6725    6719  0 07:50 ?        00:00:00 ./agent-leak-app-x86

=== 2) ps -L ===
    PID     LWP NLWP %CPU %MEM STAT WCHAN                    COMMAND
   6725    6725    3  0.6  0.1 SNl  futex_wait               agent-leak-app-
   6725    6744    3  0.0  0.1 SNl  futex_wait               agent-leak-app-
   6725    6745    3  0.0  0.1 SNl  futex_wait               agent-leak-app-

=== 3) top -b -H -n 3 -d 1 (마지막 측정) ===
    PID USER      PR  NI    VIRT    RES    SHR S  %CPU  %MEM     TIME+ COMMAND
   6725 agentus+  30  10  170172  18068   9448 S   0.0   0.1   0:00.06 agent-l+
   6744 agentus+  30  10  170172  18068   9448 S   0.0   0.1   0:00.00 agent-l+
   6745 agentus+  30  10  170172  18068   9448 S   0.0   0.1   0:00.00 agent-l+

=== 4) pstree -p ===
agent-leak-app-(6725)-+-{agent-leak-app-}(6744)
                      `-{agent-leak-app-}(6745)
```

### 3. Root Cause Analysis (원인 분석)
- **상호 배제**: `Shared_Memory_A`, `Socket_Pool_B` 자원에 배타적 락(Lock)이 걸려 있음.
- **점유 대기**: `Worker-Thread-1`은 `A`를 보유한 채 `B`를 요청하고, `Worker-Thread-2`는 `B`를 보유한 채 `A`를 요청함.
- **비선점**: 다른 스레드가 보유한 락을 강제로 회수할 수 없음.
- **순환 대기**: `Thread-1 → Socket_Pool_B → Thread-2 → Shared_Memory_A → Thread-1` 순환 고리가 형성되어 모든 스레드가 커널 `futex_wait` 상태에서 영구 대기함.

### 4. Workaround & Verification (조치 및 검증)
- **조치**: `MULTI_THREAD_ENABLE`을 `true`([`env/.env.deadlock_before`](env/.env.deadlock_before))에서 `false`([`env/.env.deadlock_after`](env/.env.deadlock_after))로 변경해 재실행.

| 구분 | 설정 | 시나리오 | 스레드 대기 상태 (`ps -L`) | 결과 |
| --- | --- | --- | --- | --- |
| **Before** | `true` | Concurrent Locking | 3개 스레드 모두 `futex_wait`, `0.0%` CPU | 약 `9.1초` 후 `BLOCKED` 무응답(Hang) |
| **After** | `false` | Healthy System Monitoring | 워커 스레드 `do_select` 정상 대기/동작 | 데드락 없이 작업·Cooldown 정상 진행 |

- **검증 로그**: [`logs/app_deadlock_after.log`](logs/app_deadlock_after.log), [`logs/diag_deadlock_after.txt`](logs/diag_deadlock_after.txt)
- **근본 해결 제안**: 멀티스레드 유지가 필요한 경우 모든 스레드의 **락 획득 순서를 일관되게 고정**(`A → B`)하거나 락 타임아웃을 도입해 순환 대기를 제거해야 함.
