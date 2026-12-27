# B4-2 미션 따라하기 실습 가이드 (OrbStack + Intel iMac `x86_64` 환경)

> **관련 문서**
> - 미션 명세서: [B4-2-mission.md](file:///Users/4321qwaszx9029/Codyssey-B4-2/etc/B4-2-mission.md)
> - 개념 학습서: [B4-2-study-guide.md](file:///Users/4321qwaszx9029/Codyssey-B4-2/etc/B4-2-study-guide.md)
> - 기존 모니터링 스크립트: [monitor.sh](file:///Users/4321qwaszx9029/Codyssey-B4-2/monitor.sh)

이 문서는 **직접 터미널에 명령어를 입력하면서 B4-2 미션을 처음부터 끝까지 완주**할 수 있도록 만든 실습용 핸즈온 가이드입니다. 모든 명령어마다 **무슨 역할인지, 옵션이 어떤 뜻인지**를 함께 정리했습니다.

---

## 목차

- [0단계: 내 실습 환경 이해하기 (Intel iMac + OrbStack + 관리자 권한 없음)](#0단계-내-실습-환경-이해하기-intel-imac--orbstack--관리자-권한-없음)
- [1단계: OrbStack 컨테이너 실행 및 필수 도구 설치](#1단계-orbstack-컨테이너-실행-및-필수-도구-설치)
- [2단계: 일반 사용자 계정 생성 및 미션 사전 준비 사항 세팅](#2단계-일반-사용자-계정-생성-및-미션-사전-준비-사항-세팅)
- [3단계: 환경변수 분리 관리 (2가지 방식 모두 실습)](#3단계-환경변수-분리-관리-2가지-방식-모두-실습)
- [4단계: `monitor.sh` 점검 및 B4-2 미션용 수정 가이드](#4단계-monitorsh-점검-및-b4-2-미션용-수정-가이드)
- [5단계: 3대 시스템 장애 재현 · 관제 · Before & After 실습](#5단계-3대-시스템-장애-재현--관제--before--after-실습)
- [6단계: 보너스 과제 — 스케줄링 알고리즘 추론 실습](#6단계-보너스-과제--스케줄링-알고리즘-추론-실습)
- [7단계: 리눅스 명령어 & 옵션 빠른 사전 (Cheat Sheet)](#7단계-리눅스-명령어--옵션-빠른-사전-cheat-sheet)

---

## 0단계: 내 실습 환경 이해하기 (Intel iMac + OrbStack + 관리자 권한 없음)

미션을 시작하기 전에 현재 작업 환경의 3가지 핵심 포인트를 확인해 둡니다.

1. **CPU 아키텍처: Intel iMac 27 (`x86_64`)**
   - [agent-app-leak](file:///Users/4321qwaszx9029/Codyssey-B4-2/agent-app-leak) 폴더에는 두 개의 바이너리가 들어 있습니다.
     - `agent-leak-app-x86` → Intel/AMD (`x86_64`)용 ✅ **이 파일을 사용합니다.**
     - `agent-leak-app-arm64` → Apple Silicon (M1~M4)용 ❌ (Intel 맥에서는 실행되지 않음)
   - 컨테이너(`ubuntu:22.04`)도 호스트 CPU와 같은 `x86_64` 리눅스로 실행되므로 `agent-leak-app-x86`을 그대로 실행할 수 있습니다.

2. **macOS 호스트 관리자(`sudo`) 권한 없음**
   - 학습용 iMac에서 macOS 측 `sudo` 권한이 없더라도 **미션 수행에는 전혀 문제가 없습니다.**
   - OrbStack이 실행하는 Ubuntu 컨테이너는 macOS와 격리된 별도의 리눅스 환경입니다. **컨테이너 내부에 들어간 순간 그 안에서는 내가 최고 관리자(`root`)**이므로, `apt-get`, `useradd`, `chown` 같은 명령어를 macOS 비밀번호 없이 자유롭게 사용할 수 있습니다.
   - 단, 미션 앱(`agent-leak-app-x86`) 자체는 보안 요구사항 때문에 `root`가 아닌 일반 사용자(`agentuser`)로 전환해서 실행해야 합니다.

3. **Docker Desktop 대신 OrbStack 사용**
   - OrbStack을 사용하면 Docker Desktop 앱이 없어도 터미널에서 표준 `docker` 명령어(`~/.orbstack/bin/docker`)와 `orb` 명령어를 그대로 쓸 수 있습니다.
   - 주의할 점: `monitor.sh` 안에서 `ufw`나 `firewall-cmd` 같은 방화벽 명령을 체크하는 부분이 있는데, 최소 Ubuntu 컨테이너에는 방화벽 데몬이 꺼져 있어 `[WARNING] Firewall ... is inactive!` 경고가 뜰 수 있습니다. 이는 정상적인 동작이며 스크립트 실행을 막지 않습니다.

---

## 1단계: OrbStack 컨테이너 실행 및 필수 도구 설치

> **작업 위치**: macOS 기본 터미널 (프로젝트 루트 `/Users/4321qwaszx9029/Codyssey-B4-2`에서 실행)

### 1.1 프로젝트 폴더 이동 및 OrbStack 상태 확인

```bash
cd /Users/4321qwaszx9029/Codyssey-B4-2
orb status
docker ps -a
```

- `cd <경로>`: 작업 디렉터리(Change Directory)를 이동합니다.
- `orb status`: OrbStack 백그라운드 엔진이 실행 중인지(`Running`) 확인합니다. 만약 꺼져 있다면 `orb start`로 켭니다.
- `docker ps -a`: 현재 생성된 컨테이너 목록을 조회합니다.
  - `-a` (`--all`): 현재 실행 중인 컨테이너뿐만 아니라 **중지(Exited)된 컨테이너까지 모두** 보여줍니다. (옵션 없이 `docker ps`만 치면 실행 중인 것만 나옵니다.)

### 1.2 Ubuntu 22.04 실습 컨테이너 생성 및 접속

이미 실행 중인 실습 컨테이너가 있다면 재사용하거나 새로 깔끔하게 `b4-2-lab`이라는 이름의 컨테이너를 만듭니다. (이미 15034 포트를 쓰고 있는 기존 컨테이너가 있다면 먼저 중지·삭제해 포트 충돌을 피합니다.)

```bash
# 기존에 15034 포트를 점유 중인 테스트 컨테이너가 있다면 정리 (필요한 경우에만)
# docker stop <컨테이너_이름_또는_ID>
# docker rm <컨테이너_이름_또는_ID>

# 새 실습 컨테이너 생성 및 bash 접속
docker run -it --name b4-2-lab -v "$(pwd):/workspace" -p 15034:15034 ubuntu:22.04 bash
```

**명령어 및 옵션 상세 설명**:
- `docker run`: 이미지를 바탕으로 새 컨테이너를 생성하고 실행합니다.
- `-i` (`--interactive`): 키보드 입력(표준 입력 `stdin`)을 컨테이너 내부로 계속 전달할 수 있도록 열어둡니다.
- `-t` (`--tty`): 가상 터미널을 할당해 사람이 읽기 좋은 프롬프트(`root@...:/#`)와 `top`/`htop` 같은 화면 제어가 동작하게 합니다. 보통 `-it`로 묶어 씁니다.
- `--name b4-2-lab`: 컨테이너에 기억하기 쉬운 이름(`b4-2-lab`)을 붙입니다. (참고: `--rm` 옵션을 함께 쓰면 컨테이너를 빠져나올 때 자동 삭제되므로, 실습 데이터를 유지하려면 `--rm`은 빼고 `--name`을 쓰는 편이 안전합니다.)
- `-v "$(pwd):/workspace"` (`--volume`): 내 macOS의 현재 폴더(`$(pwd)`, 즉 `/Users/4321qwaszx9029/Codyssey-B4-2`)를 컨테이너 내부의 `/workspace` 경로와 실시간으로 연결(마운트)합니다.
  - `$(...)`는 쉘 명령 치환 문법으로, `pwd` 명령의 결과 문자열을 그 자리에 넣어줍니다.
- `-p 15034:15034` (`--publish`): `<호스트_포트>:<컨테이너_포트>`를 연결합니다. 컨테이너 안에서 `15034` 포트로 띄운 서버에 macOS에서도 `localhost:15034`로 접근할 수 있게 됩니다.
- `ubuntu:22.04`: 사용할 운영체제 이미지 이름과 태그(버전)입니다.
- `bash`: 컨테이너가 켜지자마자 실행할 기본 쉘 프로그램입니다.

> **실습 중 팁 (컨테이너 재접속 & 두 번째 터미널 열기)**
> - **두 번째 터미널에서 관제하기**: macOS 터미널 창/탭을 하나 더 열고 아래 명령을 치면, 실행 중인 `b4-2-lab` 컨테이너 안으로 새 터미널이 추가로 붙습니다.
>   ```bash
>   docker exec -it b4-2-lab bash
>   ```
>   - `docker exec`: **이미 실행 중인** 컨테이너 안에서 추가 명령(`bash`)을 실행합니다. (`docker run`은 새 컨테이너를 만드는 것이고, `docker exec`는 기존 컨테이너에 들어가는 것입니다.)
> - **중지된 컨테이너 다시 켜기**: `exit`로 빠져나와 컨테이너가 중지됐다면 아래 두 줄로 다시 들어갑니다.
>   ```bash
>   docker start b4-2-lab
>   docker exec -it b4-2-lab bash
>   ```

### 1.3 컨테이너 내부에 미션 필수 도구 설치

컨테이너에 처음 들어가면 최소 구성의 Ubuntu이므로 `ps`, `top`, `ss`, `pstree`, `htop`, `nano` 같은 도구들이 없을 수 있습니다. 프롬프트가 `root@...:/#` 상태일 때 아래 명령으로 설치합니다.

```bash
apt-get update && apt-get install -y procps iproute2 psmisc htop nano
```

**명령어 및 옵션 상세 설명**:
- `apt-get update`: Ubuntu 패키지 저장소에서 "어떤 패키지의 최신 버전이 있는지" 목록(인덱스)을 새로 받아옵니다. 컨테이너를 켠 직후 처음 설치할 때는 반드시 먼저 실행해야 패키지를 찾을 수 있습니다.
- `&&`: 앞 명령어(`apt-get update`)가 **성공(종료 코드 0)했을 때만** 뒤 명령어(`apt-get install ...`)를 이어서 실행하는 쉘 연산자입니다.
- `apt-get install -y <패키지들>`: 패키지를 설치합니다.
  - `-y` (`--yes`): 설치 도중 "계속하시겠습니까? [Y/n]" 질문이 나올 때 자동으로 `Yes`를 선택합니다.
- 설치하는 패키지별 역할:
  - `procps`: `ps`, `top`, `pgrep`, `free`, `watch` 등 프로세스·메모리 조회 명령어 모음
  - `iproute2`: `ss` (네트워크 소켓·포트 확인 도구) 제공
  - `psmisc`: `pstree` (프로세스 부모-자식 트리 조회 도구) 제공
  - `htop`: 색상과 막대그래프로 CPU/메모리를 직관적으로 보여주는 실시간 모니터
  - `nano`: 터미널 안에서 파일을 쉽게 편집할 수 있는 초심자 친화적 텍스트 편집기 (`Ctrl+O` 저장 → `Enter` 확인 → `Ctrl+X` 종료)

설치가 끝났는지 간단히 확인해 봅니다.

```bash
which ps top ss pstree htop pgrep free
```

- `which <명령어>`: 해당 명령어의 실행 파일이 어느 경로(`/usr/bin/ps` 등)에 설치되어 있는지 출력합니다.

---

## 2단계: 일반 사용자 계정 생성 및 미션 사전 준비 사항 세팅

> **작업 위치**: 컨테이너 내부 `root` 터미널

[B4-2-mission.md](file:///Users/4321qwaszx9029/Codyssey-B4-2/etc/B4-2-mission.md#L83-L95)의 사전 준비 조건에 따르면 `agent-leak-app`은 **`root` 계정으로 실행하면 부트 시퀀스에서 실패**합니다. 따라서 `agentuser`라는 일반 계정을 만들고 필요한 디렉터리와 파일을 배치합니다.

### 2.1 일반 사용자 계정 생성

```bash
useradd -m -s /bin/bash agentuser
```

- `useradd`: 새 리눅스 사용자 계정을 생성합니다.
- `-m` (`--create-home`): 사용자의 홈 디렉터리(`/home/agentuser`)를 자동으로 함께 만듭니다. 이 옵션이 없으면 홈 폴더가 생기지 않아 설정 파일을 저장할 수 없습니다.
- `-s /bin/bash` (`--shell`): 로그인할 때 사용할 기본 쉘을 `/bin/bash`로 지정합니다. (지정하지 않으면 기능이 빈약한 `/bin/sh`가 할당될 수 있습니다.)

### 2.2 미션 필수 디렉터리 및 파일 배치

```bash
# 1) 앱 실행 폴더, 업로드 폴더, API 키 폴더, 로그 폴더를 한 번에 생성
mkdir -p /home/agentuser/agent/upload_files /home/agentuser/agent/api_keys /home/agentuser/agent/logs

# 2) 마운트된 /workspace에서 바이너리와 monitor.sh 복사
cp /workspace/agent-app-leak/agent-leak-app-x86 /home/agentuser/agent/
cp /workspace/monitor.sh /home/agentuser/agent/

# 3) secret.key 파일 생성 (미션 요구 내용: agent_api_key_test)
echo "agent_api_key_test" > /home/agentuser/agent/api_keys/secret.key

# 4) 바이너리와 monitor.sh에 실행 권한 부여
chmod +x /home/agentuser/agent/agent-leak-app-x86 /home/agentuser/agent/monitor.sh

# 5) /home/agentuser/agent 전체 소유권을 agentuser에게 넘기기
chown -R agentuser:agentuser /home/agentuser/agent
```

**명령어 및 옵션 상세 설명**:
- `mkdir -p <경로>`: 디렉터리를 생성합니다.
  - `-p` (`--parents`): 중간 경로(`/home/agentuser/agent`)가 아직 없어도 에러 내지 않고 상위 폴더까지 한꺼번에 만들어 주며, 이미 폴더가 있어도 오류를 내지 않습니다.
  - **실수로 잘못 만든 디렉터리 삭제**: 안에 하위 폴더나 파일이 들어 있으면 `rm`이나 `rm -d`로는 지워지지 않습니다(`Directory not empty`). 이럴 때는 재귀 삭제 옵션 `-r`을 붙여 `rm -r <잘못_만든_경로>`로 삭제합니다. (경로 맨 앞에 `/`를 잘못 붙이면 루트 `/` 아래에 생성되니 주의하세요.)
- `cp <원본> <대상>`: 파일(Copy)을 복사합니다.
  - `/workspace`는 macOS 프로젝트 폴더와 공유되어 있으므로, `/home/agentuser/agent/`로 복사해 두어야 컨테이너 안에서 권한(`chown`, `chmod`)을 자유롭게 다루기 편합니다.
- `echo "문자열" > <파일>`: 문자열을 화면 대신 파일로 출력(리다이렉션 `>`)합니다. 파일이 없으면 새로 만들고, 있으면 덮어씁니다. (`>>`는 파일 끝에 이어쓰기)
- `chmod +x <파일>`: 파일 모드(권한)를 변경합니다. `chmod`는 **기호 방식**과 **숫자(8진수) 방식** 두 가지를 모두 지원합니다.
  - **기호 방식 (`+x`, `-w` 등)**: 기존 `r`/`w` 권한은 유지한 채 필요한 권한만 추가(`+`)·제거(`-`)합니다. `+x`는 소유자(`u`)·그룹(`g`)·기타(`o`)에게 **실행(eXecute)** 권한을 추가하며, 실행 권한이 없으면 `./agent-leak-app-x86` 실행 시 `Permission denied`가 발생합니다.
  - **숫자 방식 (`755`, `660`, `600` 등)**: 읽기(`r`=4), 쓰기(`w`=2), 실행(`x`=1) 값을 더해 소유자·그룹·기타 3자리로 전체 권한을 한 번에 덮어씁니다. (예: `755`=`rwxr-xr-x` 실행 파일, `644`=`rw-r--r--` 일반 파일, `660`=`rw-rw----` 로그 파일, `600`=`rw-------` 비밀 키 파일)
- `chown -R agentuser:agentuser <경로>`: 파일·디렉터리의 **소유자(Owner)와 그룹(Group)**을 변경합니다.
  - `-R` (`--recursive`): 지정한 폴더뿐만 아니라 그 안의 **모든 하위 폴더와 파일까지 재귀적으로** 한 번에 바꿉니다. (`root`가 복사한 파일은 원래 `root` 소유라서, `chown`을 안 하면 `agentuser`가 로그를 쓰거나 수정할 때 권한 오류가 납니다.)
  - **주의 (일회성 적용)**: `chown -R`은 **실행 시점에 이미 존재하는 항목에만** 적용됩니다. 이후 새로 생성되는 파일은 **그 파일을 만든 계정 소유**가 되므로, `su - agentuser`로 전환한 뒤에 작업하면 자동으로 `agentuser` 소유가 됩니다. 반대로 `root` 상태에서 해당 폴더에 파일을 추가했다면 `chown`을 다시 해줘야 합니다.

### 2.3 일반 사용자로 전환 및 사전 조건 검증

```bash
su - agentuser
```

- `su - agentuser` (`Substitute User`): `root`에서 `agentuser` 계정으로 전환합니다.
  - `-` (또는 `-l`): **로그인 쉘로 전환**하는 핵심 옵션입니다. 현재 작업 디렉터리를 `/home/agentuser`로 옮기고 `~/.bash_profile`, `~/.bashrc`, `HOME`, `USER` 같은 환경변수를 `agentuser` 기준으로 깔끔하게 새로 불러옵니다. (`-`를 빼고 `su agentuser`만 치면 `root`의 경로와 환경변수가 일부 남아 혼동되기 쉽습니다.)

전환 후 아래 명령으로 준비 상태를 점검합니다.

```bash
whoami
id
cd ~/agent
ls -la
cat api_keys/secret.key
ss -tulpn | grep 15034
```

**명령어 및 옵션 상세 설명**:
- `whoami`: 현재 로그인된 사용자 이름(`agentuser`)을 출력합니다. (`root`가 아니어야 통과!)
- `id`: 현재 사용자의 숫자 ID(`uid=1000(agentuser) gid=1000(agentuser)`)를 보여줍니다.
- `ls -la`: 파일 목록을 자세히 조회합니다.
  - `-l`: 권한(`-rwxr-xr-x`), 소유자, 크기(바이트), 수정 시각까지 상세 표시
  - `-a`: 점(`.`)으로 시작하는 숨김 파일(예: `.env`, `.bash_profile`)까지 모두 표시
- `cat <파일>`: 파일 내용을 처음부터 끝까지 화면에 출력합니다. `agent_api_key_test`가 출력되어야 합니다.
- `ss -tulpn | grep 15034`: 현재 `15034` 포트를 이미 쓰고 있는 프로그램이 있는지 확인합니다. (아무것도 출력되지 않아야 포트 충돌 없이 실행 가능합니다.)
  - `-t`: TCP 소켓만 표시
  - `-u`: UDP 소켓만 표시
  - `-l`: 현재 연결을 기다리는(`LISTEN`) 상태의 소켓만 표시
  - `-p`: 포트를 점유한 프로세스 이름/PID 표시
  - `-n`: 포트 번호를 서비스 이름(`http` 등)으로 바꾸지 않고 숫자(`15034`) 그대로 표시

---

## 3단계: 환경변수 분리 관리 (2가지 방식 모두 실습)

`agent-leak-app-x86`은 아래 8개의 환경변수를 읽어 동작합니다. 환경변수를 명령줄에 매번 길게 치는 대신 **별도 파일로 분리해 관리**하면, Before/After 실험을 실수 없이 빠르게 반복할 수 있습니다.

| 환경변수 | 필수 조건 ([B4-2-mission.md](file:///Users/4321qwaszx9029/Codyssey-B4-2/etc/B4-2-mission.md#L83-L95)) | 실습 기본값 예시 |
| --- | --- | --- |
| `AGENT_HOME` | 필수 경로 설정 | `/home/agentuser/agent` |
| `AGENT_PORT` | `15034` (고정) | `15034` |
| `AGENT_UPLOAD_DIR` | `$AGENT_HOME/upload_files` (존재 필수) | `/home/agentuser/agent/upload_files` |
| `AGENT_KEY_PATH` | `$AGENT_HOME/api_keys` (존재 필수) | `/home/agentuser/agent/api_keys` |
| `AGENT_LOG_DIR` | 로그 디렉터리 (존재 + 쓰기 권한) | `/home/agentuser/agent/logs` |
| `MEMORY_LIMIT` | 정수, `50`~`512` (단위: MB) | `256` |
| `CPU_MAX_OCCUPY` | 정수, `10`~`100` (단위: %) | `100` |
| `MULTI_THREAD_ENABLE` | `true` / `false` (`1`/`0`, `yes`/`no`) | `false` |

> **중요**: 아래 두 방식(방식 A `export` 스크립트, 방식 B `.env` 파일) 중 **둘 다 원리를 익혀두고, 실제 장애 테스트에서는 편한 한 가지를 선택해 사용**하면 됩니다. (보통 장애 케이스별 테스트는 방식 B의 `.env.oom`, `.env.cpu`, `.env.deadlock`처럼 파일을 나눠 두는 것이 매우 편리합니다.)

---

### 방식 A: `export` 파일 방식 (`env_export.sh` + `source`, 또는 `~/.bash_profile`)

쉘 스크립트 안에 `export 변수=값`을 적어두고 `source` 명령으로 현재 터미널 세션에 불러오는 전통적인 방식입니다.

#### A-1. `env_export.sh` 파일 만들기

`/home/agentuser/agent` 디렉터리에서 아래 명령을 그대로 입력(또는 복사)합니다.

```bash
cd ~/agent

cat << 'EOF' > env_export.sh
export AGENT_HOME="/home/agentuser/agent"
export AGENT_PORT="15034"
export AGENT_UPLOAD_DIR="${AGENT_HOME}/upload_files"
export AGENT_KEY_PATH="${AGENT_HOME}/api_keys"
export AGENT_LOG_DIR="${AGENT_HOME}/logs"

# 장애 실험용 제어 변수 (필요 시 값 수정)
export MEMORY_LIMIT="256"
export CPU_MAX_OCCUPY="100"
export MULTI_THREAD_ENABLE="false"
EOF
```

**문법 상세 설명**:
- `cat << 'EOF' > env_export.sh`: **Here Document(히어독)** 문법입니다. 다음 줄부터 `EOF`가 단독으로 나올 때까지의 모든 텍스트를 `env_export.sh` 파일에 그대로 저장합니다.
  - `'EOF'`에 작은따옴표를 붙이면 안의 `${AGENT_HOME}`이 파일 작성 시점에 미리 치환되지 않고 문자 그대로 저장됩니다.
- `export 변수=값`: 일반 변수는 현재 쉘에서만 보이고 끝이지만, `export`를 붙이면 **이 쉘에서 실행하는 자식 프로그램(`agent-leak-app-x86`, `monitor.sh`)에게도 변수가 상속**됩니다.

#### A-2. 현재 터미널에 적용 및 확인

```bash
source ~/agent/env_export.sh
env | grep -E "^(AGENT_|MEMORY_|CPU_|MULTI_)"
```

- `source <파일>` (또는 축약형 `. <파일>`): 파일을 **현재 쉘 안에서** 한 줄씩 실행합니다.
  - **초심자가 가장 자주 하는 실수**: `./env_export.sh`처럼 실행하면 새로운 자식 쉘(서브쉘)이 잠깐 열렸다가 변수 설정 후 닫혀버려서 **현재 터미널에는 환경변수가 하나도 남지 않습니다.** 반드시 `source`를 붙여야 합니다!
- `env`: 현재 쉘에 등록된 모든 환경변수를 출력합니다.
- `grep -E "^(AGENT_|MEMORY_|CPU_|MULTI_)"`: 특정 접두사로 시작(`^`)하는 줄만 골라냅니다.
  - `-E` (`--extended-regexp`): 확장 정규표현식(`|`, `()` 등)을 특수문자로 인식시킵니다. (`-E`가 없으면 `|`가 일반 글자로 취급됩니다.)

#### A-3. (선택) 터미널을 새로 열 때마다 자동 적용하고 싶다면 (`~/.bash_profile`)

```bash
echo 'source /home/agentuser/agent/env_export.sh' >> ~/.bash_profile
source ~/.bash_profile
```

- `>>`: 기존 `~/.bash_profile` 내용을 지우지 않고 **맨 마지막 줄에 추가**합니다. (`>`를 잘못 쓰면 기존 파일이 덮어써지니 주의하세요!)
- 참고: `su - agentuser`로 새로 접속할 때는 `~/.bash_profile`이 자동 실행되지만, `docker exec`로 바로 들어오거나 이미 열린 터미널에서는 `source ~/.bash_profile`을 한 번 실행해야 반영됩니다.

---

### 방식 B: `.env` 파일 방식 (`KEY=VALUE` + `set -a`)

실무(Docker, Python, Node.js 등)에서 가장 널리 쓰는 방식입니다. 파일 안에는 `export` 키워드 없이 순수하게 `이름=값`만 적어두고, 쉘 옵션(`set -a`)을 잠깐 켜서 한꺼번에 `export` 상태로 불러옵니다.

#### B-1. `.env` 파일 작성 규칙과 예시

```bash
cd ~/agent

cat << 'EOF' > .env
AGENT_HOME=/home/agentuser/agent
AGENT_PORT=15034
AGENT_UPLOAD_DIR=${AGENT_HOME}/upload_files
AGENT_KEY_PATH=${AGENT_HOME}/api_keys
AGENT_LOG_DIR=${AGENT_HOME}/logs

MEMORY_LIMIT=256
CPU_MAX_OCCUPY=100
MULTI_THREAD_ENABLE=false
EOF
```

**작성 시 주의사항**:
- `=` 양옆에 **절대 공백을 넣지 마세요.** (`MEMORY_LIMIT = 256` ❌ → `MEMORY_LIMIT=256` ✅)
- 변수 참조 중괄호 오타를 주의하세요. (`${{AGENT_HOME}` ❌ → `${AGENT_HOME}` ✅ / 중괄호가 겹치면 `source` 시 `bad substitution` 오류가 발생합니다. 오류가 나면 수정 후 다시 `source`하고 `set +a`로 닫아 주세요.)
- **`nano`로 `.env` 파일을 수정·저장할 때 줄바꿈 포맷 주의**: `Ctrl + O`(저장)를 눌렀을 때 하단 파일명 앞에 **`[Mac Format]`(`\r`)이나 `[DOS Format]`(`\r\n`) 표시가 없는지** 확인하고 `Enter`를 누르세요. (실수로 `M-M`이 눌려 Mac 포맷으로 저장되면 bash가 줄바꿈을 인식하지 못해 앱 부팅 시 `[2/6] Verifying Environment Variables [FAIL]` 및 출력 깨짐이 발생합니다. `Esc` 후 `M`으로 해제하거나 `cat -A 파일명`으로 줄 끝에 `^M` 대신 `$`만 있는지 확인하세요.)
- `.env` 파일에는 `export`를 쓰지 않기 때문에 다른 도구(Docker Compose, Python `python-dotenv` 등)에서도 재사용할 수 있습니다.

#### B-2. `.env` 파일을 현재 터미널 환경변수로 불러오기

```bash
set -a
source ~/agent/.env
set +a
```

한 줄로 합쳐서 실행할 수도 있습니다:

```bash
set -a; source ~/agent/.env; set +a
```

**명령어 및 옵션 상세 설명**:
- `set -a` (`allexport` 켜기): 지금부터 정의하거나 수정하는 **모든 변수를 자동으로 `export` 처리**하라는 쉘 옵션입니다.
- `source ~/agent/.env`: `.env` 파일 안의 `KEY=VALUE` 줄들을 현재 쉘에서 실행합니다. `set -a`가 켜져 있으므로 모든 항목이 자동으로 환경변수가 됩니다.
- `set +a` (`allexport` 끄기): 자동 export 모드를 다시 끕니다. (`set`에서는 `-`가 옵션 켜기, `+`가 옵션 끄기입니다. 헷갈리기 쉬우니 기억해 두세요!)
- 확인하기:
  ```bash
  env | grep -E "^(AGENT_|MEMORY_|CPU_|MULTI_)"
  ```

#### B-3. (추천) 장애 케이스별 `.env` 파일 분리 패턴

Before & After 실험을 깔끔하게 하려면 아래처럼 설정 파일을 여러 개 만들어 두고 필요할 때만 바꿔 부르면 편합니다.

```bash
# 예: OOM Before(128MB) vs After(512MB) 파일 따로 만들기
cp ~/agent/.env ~/agent/.env.oom_before
cp ~/agent/.env ~/agent/.env.oom_after

# 방법 1: sed로 MEMORY_LIMIT 숫자만 바로 치환 (가장 빠름)
sed -i 's/^MEMORY_LIMIT=.*/MEMORY_LIMIT=128/' ~/agent/.env.oom_before
sed -i 's/^MEMORY_LIMIT=.*/MEMORY_LIMIT=512/' ~/agent/.env.oom_after

# 잘 바뀌었는지 확인
grep MEMORY_LIMIT ~/agent/.env.oom_before ~/agent/.env.oom_after
```

직접 눈으로 보며 수정하고 싶다면 `nano ~/agent/.env.oom_before`로 열어 숫자만 바꾼 뒤 `Ctrl + O` → (하단에 `[Mac Format]` 표시가 없는지 확인 후) `Enter` → `Ctrl + X`로 저장하면 됩니다. 실행 전에는 `set -a; source ~/agent/.env.oom_before; set +a`로 불러오면 됩니다.

> **보안 팁**: 실제 프로젝트에서는 `.env` 파일에 API 키·비밀번호가 들어가므로 `.gitignore`에 `.env*`를 추가해 Git에 올라가지 않게 관리하는 것이 원칙입니다.

---

## 4단계: `monitor.sh` 점검 및 B4-2 미션용 수정 가이드

현재 프로젝트에 있는 원본 [monitor.sh](file:///Users/4321qwaszx9029/Codyssey-B4-2/monitor.sh)는 이전 과제나 다른 환경 기준으로 작성되어 있어, **그대로 실행하면 B4-2 미션에서 실패하거나 원하는 관측 데이터를 못 얻을 수 있습니다.**

### 4.1 원본 `monitor.sh`에서 수정이 필요한 4가지 지점

1. **감시 대상 프로세스 이름 불일치 (5행)**
   - 원본: `APP_NAME="agent_app.py"`
   - 문제: B4-2에서 실행하는 프로그램 이름은 `agent-leak-app-x86`입니다. 18행 `pgrep -f "${APP_NAME}"`이 항상 실패(`Process not running`)하고 `exit 1`로 종료됩니다.
   - 수정: `APP_NAME="agent-leak-app"`으로 변경합니다.
   - 참고: 리눅스 커널은 프로세스 이름(`comm`)을 최대 15글자까지만 저장하기 때문에 `agent-leak-app-x86`(18글자)을 `pgrep -x`(정확히 이름 일치)로 찾으면 못 찾을 수 있습니다. 전체 명령줄(커맨드라인)에서 찾는 `pgrep -f`를 쓰고, 자기 자신(`monitor.sh`)이 잘못 잡히지 않게 `APP_NAME="agent-leak-app-x86"` 또는 `pgrep -f "/agent-leak-app"`처럼 매칭합니다.

2. **로그 저장 경로 권한 오류 (7행)**
   - 원본: `LOG_DIR="/var/log/agent-app"`
   - 문제: `/var/log`는 `root`만 쓸 수 있는 시스템 폴더입니다. 일반 계정(`agentuser`)으로 `monitor.sh`를 실행하면 128행 `echo ... >> "${LOG_FILE}"`에서 `Permission denied` 오류가 발생합니다.
   - 수정: 환경변수 `AGENT_LOG_DIR`을 우선 사용하고, 설정이 안 되어 있으면 `/home/agentuser/agent/logs`를 기본값으로 쓰도록 바꿉니다 (`LOG_DIR="${AGENT_LOG_DIR:-/home/agentuser/agent/logs}"` + `mkdir -p "${LOG_DIR}"`).

3. **시스템 전체 자원만 측정하고 프로세스별 CPU/메모리(`RSS`)를 안 찍는 문제 (54~75행)**
   - 원본: `/proc/stat`과 `free`로 **컨테이너(OS) 전체의 CPU·메모리 %**만 계산합니다.
   - 문제: OrbStack 리눅스 VM의 전체 RAM이 수 GB 이상으로 크면, `agent-leak-app-x86`이 128MB~256MB 메모리를 누수하더라도 시스템 전체 `MEM Usage`는 `1.2% → 2.5%` 정도로 미미하게 변해 상승 패턴을 직관적으로 보기 어렵습니다. 미션에서는 **해당 프로세스의 물리 메모리(RSS, MB)와 프로세스 CPU(%)**가 핵심 증거입니다.
   - 수정: `0.5초` 간격의 `/proc/${APP_PID}/stat` 차분(`utime + stime`)으로 **순간 프로세스 CPU(%)**를 `top`과 동일 기준(1코어=100%)으로 계산하고(`ps -o %cpu=`는 프로세스 시작 이후 누적 평균이라 순간 스파이크가 희석됨), `ps -p "${APP_PID}" -o %mem=,rss=,nlwp=` 명령으로 대상 프로세스만의 `%MEM`, 실제 물리 메모리(`RSS` KB → MB 변환), 스레드 수(`NLWP`)를 함께 수집하고 로그에 남깁니다.

4. **1회 실행 vs 주기적 연속 관제**
   - 원본 `monitor.sh`는 실행하면 **1번만 측정하고 즉시 끝납니다.** 메모리 상승 곡선이나 CPU 스파이크를 관측하려면 `while` 반복문 또는 `watch` 명령으로 2~5초마다 반복 실행해야 데이터가 쌓입니다.

---

### 4.2 B4-2 미션용 수정판 `monitor.sh` 코드

기존 원본 [monitor.sh](file:///Users/4321qwaszx9029/Codyssey-B4-2/monitor.sh)를 덮어쓰지 않고, 컨테이너 안의 작업 폴더(`/home/agentuser/agent/monitor.sh`)에 수정 버전을 작성해 학습·실습하는 것을 권장합니다.

```bash
cd ~/agent

cat << 'EOF' > ~/agent/monitor.sh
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
EOF

chmod +x ~/agent/monitor.sh
```

**스크립트 안의 핵심 명령어 & 옵션 해설**:
- `${VAR:-기본값}`: 쉘 매개변수 확장 문법입니다. `VAR`가 비어 있거나 선언되지 않았을 때만 오른쪽 `기본값`을 사용합니다.
- `pgrep -f "${APP_NAME}"`: 실행 중인 프로세스의 **전체 실행 명령줄(`-f`)**에서 문자열과 일치하는 PID 목록을 찾습니다.
  - `| tail -n 1`: 목록의 **마지막(`-n 1`) PID 1개**를 가져옵니다. `agent-leak-app-x86`은 실행 시 가벼운 부모 로더(RSS 약 `2.0 MB`, 스레드 1개)가 실제 워크로드를 수행하는 자식 워커 프로세스를 띄우는 구조(PyInstaller 바이너리)입니다. `head -n 1`을 쓰면 부모 로더만 잡혀 `Process RSS`가 계속 `2.0 MB`로 고정되므로, 반드시 `tail -n 1`로 실제 자식 워커 PID를 잡아야 합니다.
- `ss -tuln`: TCP(`-t`), UDP(`-u`), 대기 중(`-l`), 숫자 포트(`-n`) 목록을 출력합니다.
- `/proc/${APP_PID}/stat` 차분(`get_proc_cpu_ticks`): `ps -o %cpu=`는 **프로세스 시작 이후 누적 평균**이라 초반 대기 시간이 섞이면 순간 CPU 스파이크가 낮게 표시됩니다. `System CPU` 측정에 쓰는 `sleep 0.5` 전후로 `/proc/${APP_PID}/stat`의 `utime + stime` 틱 차이를 구해 `NUM_CPUS`를 곱하면 `top`과 동일한 기준(1코어=100%)의 **순간 프로세스 CPU 사용률**을 얻을 수 있습니다.
  - `sub(/^.*\) /, "")`: 프로세스 이름(`comm`) 안에 공백이나 괄호가 있어도 마지막 `)` 뒤부터 필드를 계산해 `$12`(`utime`)와 `$13`(`stime`) 위치를 안전하게 맞춥니다.
- `ps -p "${APP_PID}" -o %mem=,rss=,nlwp=`:
  - `-p <PID>`: 특정 PID 프로세스 정보만 조회
  - `-o <컬럼목록>`: 출력할 열을 직접 지정합니다. 열 이름 뒤에 `=`를 붙이면(`%mem=`) 제목 줄(헤더)을 숨기고 숫자 값만 깔끔하게 출력합니다.
  - `rss`: 실제 물리 메모리(RAM) 점유량 (단위: KB이므로 `1024`로 나누면 MB가 됩니다)
  - `nlwp`: 해당 프로세스가 가진 스레드 개수(Number of Light Weight Processes)
- `df -P /`: 루트 파일 시스템(`/`)의 디스크 사용량을 POSIX 표준 1줄 포맷(`-P`)으로 출력합니다.
- `stat -c%s "${LOG_FILE}"`: 파일의 크기(바이트, `%s`)를 custom 포맷(`-c`)으로 조회합니다.
- `awk '...'`: 줄 단위로 텍스트를 공백 기준 열(`$1`, `$2`, ...)로 쪼개 계산·필터링·통계를 내는 리눅스 대표 텍스트 처리 언어입니다.

### 4.3 `monitor.sh` 연속 실행 방법 3가지

```bash
# 방법 1: 3초마다 화면을 지우고 최신 결과만 보기 (Ctrl+C로 종료)
watch -n 3 ~/agent/monitor.sh

# 방법 2: 앱이 꺼져도 계속 감시하며 누적 출력하기 (Ctrl+C로 직접 종료)
while true; do ~/agent/monitor.sh; sleep 3; done

# 방법 3: 앱이 살아있는 동안만 반복하고, 앱이 죽으면 자동 종료하기 (실습 5단계 추천)
while ~/agent/monitor.sh; do sleep 3; done
```

- `watch -n 3 <명령>`: 지정한 명령을 `-n 3`(3초 간격)마다 반복 실행해 전체 화면을 갱신해 보여줍니다.
- `while true; do ...; sleep 3; done`: 조건이 항상 참(`true`)인 무한 반복문입니다. 앱이 죽어 `monitor.sh`가 `[FAIL]`(`exit 1`)을 반환해도 **멈추지 않고 계속 반복**되므로 `Ctrl+C`로 직접 중단해야 합니다.
- `while ~/agent/monitor.sh; do sleep 3; done`: `true` 없이 `monitor.sh` 자체를 조건 자리에 넣는 방식입니다. `monitor.sh`가 성공(종료 코드 `0`)일 때만 `sleep 3` 후 반복하고, 앱이 죽어 `exit 1`을 반환하면 **반복문이 자동으로 종료**됩니다. (단, 앱을 먼저 실행해 둔 상태에서 켜야 첫 체크에서 바로 끝나지 않습니다.)

---

## 5단계: 3대 시스템 장애 재현 · 관제 · Before & After 실습

실습은 **터미널 창 2개를 나란히 띄우고** 진행하는 것이 가장 편합니다.

- **터미널 1 (앱 실행용)**: 환경변수를 불러온 뒤 `agent-leak-app-x86`을 실행하고, 화면 출력과 로그 파일 저장을 동시에 합니다.
- **터미널 2 (관제/증거 수집용)**: 아래 명령으로 같은 컨테이너에 `agentuser`로 추가 접속해 `monitor.sh`, `ps`, `top`, `pstree`를 실행합니다.

```bash
# [터미널 2] macOS 새 터미널에서 컨테이너 안의 agentuser로 바로 접속
docker exec -it b4-2-lab su - agentuser
```

그리고 터미널 2에서도 `AGENT_LOG_DIR` 등 환경변수를 쓸 수 있게 불러둡니다:

```bash
# [터미널 2]
set -a; source ~/agent/.env; set +a
cd ~/agent
```

> **공통 실행 패턴 (`tee` 명령어 활용)**
> 터미널 1에서 앱을 실행할 때 그냥 실행하면 터미널을 닫거나 스크롤이 지나갔을 때 로그를 놓칠 수 있습니다. 아래와 같이 `2>&1 | tee`를 쓰면 **화면에도 실시간으로 출력되면서 동시에 파일에도 저장**됩니다.
> ```bash
> ./agent-leak-app-x86 2>&1 | tee "$AGENT_LOG_DIR/app_테스트명.log"
> ```
> - `2>&1`: 표준 에러(`2`, stderr) 출력을 표준 출력(`1`, stdout)과 같은 통로로 합칩니다. 파이프(`|`)는 기본적으로 표준 출력(`1`)만 넘기기 때문에, 에러 로그까지 모두 파일에 담으려면 필수입니다.
> - `tee <파일>`: 파이프로 들어온 데이터를 T자 관처럼 **화면에 출력 + 파일에 저장**을 동시에 수행합니다. (기존 파일에 이어쓰려면 `tee -a` 옵션을 붙입니다.)

> **실습 간 초기화 팁**: 케이스가 바뀔 때마다 이전 `monitor.log`가 섞이지 않도록 백업해 두면 보고서용 통계를 정리하기가 훨씬 깔끔합니다.
> ```bash
> mv "$AGENT_LOG_DIR/monitor.log" "$AGENT_LOG_DIR/monitor_oom_before.log" 2>/dev/null || true
> ```

---

### 실습 5-1: OOM (메모리 누수 & `MemoryGuard`)

#### 1) Before 실행 (`MEMORY_LIMIT=128`, 낮은 한계치로 빠른 재현)

**[터미널 1] 환경변수 설정 및 앱 실행**

```bash
cd ~/agent
cat << 'EOF' > .env.oom_before
AGENT_HOME=/home/agentuser/agent
AGENT_PORT=15034
AGENT_UPLOAD_DIR=${AGENT_HOME}/upload_files
AGENT_KEY_PATH=${AGENT_HOME}/api_keys
AGENT_LOG_DIR=${AGENT_HOME}/logs
MEMORY_LIMIT=128
CPU_MAX_OCCUPY=30
MULTI_THREAD_ENABLE=false
EOF

set -a; source ~/agent/.env.oom_before; set +a
./agent-leak-app-x86 2>&1 | tee "$AGENT_LOG_DIR/app_oom_before.log"
```

**[터미널 2] 실시간 관제 (RSS 상승 관측)**

```bash
# 3초마다 monitor.sh로 RSS(MB) 증가 관측 (앱 종료 시 exit 1로 멈춤)
while ~/agent/monitor.sh; do sleep 3; done
```

- `while ~/agent/monitor.sh; do sleep 3; done`: `monitor.sh`가 성공(종료 코드 0)하는 동안만 3초마다 반복하다가, 앱이 죽어서 `monitor.sh`가 `exit 1`을 반환하면 반복문이 자동으로 멈춥니다! (`while true; do ...`로 입력하면 실패해도 멈추지 않으니 `true`를 빼고 입력해야 합니다.)

또는 `ps`로 PID, 실제 물리 메모리(`rss` KB), 경과 시간(`etime`)만 간단히 볼 수도 있습니다:

```bash
PID=$(pgrep -f '[a]gent-leak-app-x86' | tail -n 1)
ps -p "$PID" -o pid,ppid,%cpu,%mem,rss,vsz,etime,stat,comm
```

- `etime`: 프로세스가 시작된 후 지금까지 살아있는 **경과 시간(Elapsed Time)**입니다. Before & After 생존 시간 비교에 아주 유용합니다.

**[종료 후 증거 추출]**

앱이 종료되면 터미널 1의 로그에서 핵심 문장을 뽑아냅니다.

```bash
grep -nE "MemoryGuard|Memory limit|SELF-TERMINATED" "$AGENT_LOG_DIR/app_oom_before.log"
cat "$AGENT_LOG_DIR/monitor.log"
```

- `grep -nE "패턴1|패턴2" <파일>`:
  - `-n` (`--line-number`): 일치한 줄이 파일의 **몇 번째 줄인지 줄 번호**를 앞에 붙여줍니다.
  - `-E`: `|`(OR) 정규표현식을 사용합니다.

#### 2) After 실행 (`MEMORY_LIMIT=512`, 임시 조치 검증)

```bash
# [터미널 2] 기존 monitor.log 백업
mv "$AGENT_LOG_DIR/monitor.log" "$AGENT_LOG_DIR/monitor_oom_before.log"

# [터미널 1] MEMORY_LIMIT만 512로 올려서 재실행
cp ~/agent/.env.oom_before ~/agent/.env.oom_after
sed -i 's/MEMORY_LIMIT=128/MEMORY_LIMIT=512/' ~/agent/.env.oom_after

set -a; source ~/agent/.env.oom_after; set +a
./agent-leak-app-x86 2>&1 | tee "$AGENT_LOG_DIR/app_oom_after.log"
```

- `sed -i 's/기존/변경/' <파일>`: 파일 내용을 열지 않고 문자열을 바로 치환합니다. (`-i`: in-place, 원본 파일 직접 수정)
- 터미널 2에서 동일하게 `while ~/agent/monitor.sh; do sleep 3; done`으로 관측한 뒤, **Before(128MB) 대비 After(512MB)에서 생존 시간(`etime`)과 종료 전 최대 RSS(MB)가 어떻게 늘었는지** 비교 기록합니다. (참고: 512MB 도달 전에 충분히 생존 증가가 확인되면 `Ctrl+C`로 중단해도 되며, 가급적 한계 도달 또는 충분한 시간 비교 데이터를 모읍니다.)

---

### 실습 5-2: CPU 과점유 (CPU Spike & `Watchdog`)

`CPU_MAX_OCCUPY`는 Watchdog 차단 임계치가 아니라 **앱이 발생시키는 최대 CPU 점유율 설정값**입니다. `30%` 같은 낮은 값은 정상 시나리오(`[Healthy System Monitoring]`)로 진입하므로, **Before에서 높은 값(`100` 또는 `90`)으로 CPU 스파이크 및 Watchdog `SIGTERM` 장애를 재현**하고 **After에서 낮은 값(`30`)으로 낮춰 안정화 여부를 비교**합니다.

#### 1) Before 실행 (`CPU_MAX_OCCUPY=100`, 높은 CPU 점유로 Watchdog 동작 재현)

터미널 1에서 앱을 먼저 띄운 뒤 터미널 2로 넘어가 수동으로 `PID`를 조회해 `top`을 실행하면, **시작 직후 몇 초간의 CPU 측정 기록이 누락**됩니다. 특히 `CPU_MAX_OCCUPY=100`처럼 Watchdog이 빠르게 `SIGTERM`을 보내는 케이스에서는 창을 전환하는 사이 스파이크가 지나가거나 프로세스가 이미 종료될 수 있습니다.

따라서 **터미널 2에서 프로세스 생성을 미리 대기(`until`)해 둔 상태에서 터미널 1을 실행**합니다. (`-ge 2` 조건은 부모 로더와 실제 자식 워커 프로세스 2개가 모두 뜰 때까지 기다리기 위한 것입니다.)

**[터미널 2] 사전 대기 설정 (터미널 1 실행 전에 먼저 입력)**

리포트에 붙여넣을 텍스트 증거로 저장하는 **`top` 배치 모드(`-b`)** 대기 명령입니다:

```bash
# 터미널 1 실행 전에 먼저 걸어두기 (부모 로더 + 자식 워커 2개가 뜰 때까지 0.2초 간격 대기)
until [ "$(pgrep -fc '[a]gent-leak-app-x86')" -ge 2 ]; do sleep 0.2; done
PID=$(pgrep -f '[a]gent-leak-app-x86' | tail -n 1)
top -b -n 10 -d 1 -p "$PID" > "$AGENT_LOG_DIR/top_cpu_before.txt"
cat "$AGENT_LOG_DIR/top_cpu_before.txt"
```

- `until [ ... ]; do sleep 0.2; done`: 조건이 참이 될 때까지 0.2초 간격으로 대기하다가, 조건을 만족하는 즉시 다음 줄(`PID=...`, `top ...`)을 실행합니다.
- `pgrep -fc '[a]gent-leak-app-x86'`:
  - `-f`: 전체 명령줄 기준으로 검색하고, `-c`: 일치하는 프로세스 **개수**만 반환합니다.
  - `[a]gent-leak-app-x86`: 첫 글자에 대괄호(`[a]`)를 씌워 `pgrep` 자기 자신이나 대기 중인 셸 명령줄이 검색 결과에 오탐되는 것을 방지합니다.
  - `-ge 2`: 부모 로더(약 2MB)가 실제 자식 워커 프로세스까지 띄워 총 2개 이상이 될 때까지 기다린 뒤, `tail -n 1`로 실제 자식 워커의 PID를 잡습니다.
- `top -b -n 10 -d 1`:
  - `-b` (`--batch`): 화면 제어 문자 없이 순수 텍스트로 출력해 파일 저장(`>`)이나 파이프(`|`)에 적합합니다.
  - `-n 10`: 10번만 측정하고 자동 종료합니다.
  - `-d 1`: 측정 간격(Delay)을 1초로 설정합니다.

파일 저장 대신 **실시간 `top` 화면**으로 보고 싶다면, 역시 터미널 1 실행 전에 아래와 같이 대기시켜 둡니다:

```bash
# 실시간 top 화면으로 특정 PID만 집중 감시 (터미널 1 실행 전에 먼저 입력)
until [ "$(pgrep -fc '[a]gent-leak-app-x86')" -ge 2 ]; do sleep 0.2; done
PID=$(pgrep -f '[a]gent-leak-app-x86' | tail -n 1)
top -p "$PID"
```

**`top` 화면 안에서 누를 수 있는 단축키**:
- `P` (대문자): CPU 사용률 높은 순 정렬
- `M` (대문자): 메모리 사용률 높은 순 정렬
- `H` (대문자): 스레드별 보기 모드 켜기/끄기
- `1` (숫자): 전체 CPU 합계 대신 코어(`Cpu0`, `Cpu1`, ...)별 점유율 펼쳐보기
- `q`: `top` 종료

> **팁: `monitor.sh`도 미리 켜두기**
> `monitor.sh`는 앱이 아직 없거나 포트가 열리지 않았을 때 `[FAIL]`만 출력하고 `monitor.log`에는 기록하지 않습니다. 수정된 `monitor.sh`는 0.5초 `/proc/${APP_PID}/stat` 차분으로 **순간 CPU 스파이크까지 정확히 잡으므로**, 터미널 1 시작 전에 `while true; do ~/agent/monitor.sh; sleep 1; done`을 별도 탭에 먼저 켜두면 앱이 기동되는 즉시(0초 시점부터) `monitor.log`에 실시간 CPU/RSS 기록이 시작됩니다. (확인 완료 후 `Ctrl+C`로 종료)

**[터미널 1] 환경변수 설정 및 앱 실행**

```bash
cd ~/agent
cat << 'EOF' > .env.cpu_before
AGENT_HOME=/home/agentuser/agent
AGENT_PORT=15034
AGENT_UPLOAD_DIR=${AGENT_HOME}/upload_files
AGENT_KEY_PATH=${AGENT_HOME}/api_keys
AGENT_LOG_DIR=${AGENT_HOME}/logs
MEMORY_LIMIT=512
CPU_MAX_OCCUPY=100
MULTI_THREAD_ENABLE=false
EOF

set -a; source ~/agent/.env.cpu_before; set +a
./agent-leak-app-x86 2>&1 | tee "$AGENT_LOG_DIR/app_cpu_before.log"
```

**[종료 후 증거 추출]**

```bash
grep -nE "WATCHDOG|SIGTERM|CPU|ABORT" "$AGENT_LOG_DIR/app_cpu_before.log"
```

#### 2) After 실행 (`CPU_MAX_OCCUPY=30`, CPU 점유율 하향으로 안정화 검증)

**[터미널 2] 이전 `monitor.log` 백업 및 사전 대기 설정 (터미널 1 실행 전에 먼저 입력)**

```bash
# 이전 monitor.log 백업
mv "$AGENT_LOG_DIR/monitor.log" "$AGENT_LOG_DIR/monitor_cpu_before.log" 2>/dev/null || true

# 자식 워커 기동 즉시 top 배치 수집 시작
until [ "$(pgrep -fc '[a]gent-leak-app-x86')" -ge 2 ]; do sleep 0.2; done
PID=$(pgrep -f '[a]gent-leak-app-x86' | tail -n 1)
top -b -n 10 -d 1 -p "$PID" > "$AGENT_LOG_DIR/top_cpu_after.txt"
cat "$AGENT_LOG_DIR/top_cpu_after.txt"
```

**[터미널 1] `CPU_MAX_OCCUPY` 하향 후 실행**

```bash
cp ~/agent/.env.cpu_before ~/agent/.env.cpu_after
sed -i 's/CPU_MAX_OCCUPY=100/CPU_MAX_OCCUPY=30/' ~/agent/.env.cpu_after

set -a; source ~/agent/.env.cpu_after; set +a
./agent-leak-app-x86 2>&1 | tee "$AGENT_LOG_DIR/app_cpu_after.log"
```

- 사전 대기 방식으로 수집된 `top_cpu_before.txt` / `top_cpu_after.txt`(및 `while true; do ~/agent/monitor.sh; sleep 1; done`으로 기록한 `monitor_cpu_before.log` / `monitor.log`)와 `app_cpu_before.log` / `app_cpu_after.log`를 통해 **Before(100% → CPU Spike 및 Watchdog `SIGTERM` 종료)** vs **After(30% → `[ OK ]` Healthy System Monitoring, Watchdog 미발동 및 안정 유지)**를 비교합니다.

---

### 실습 5-3: 교착상태 (Deadlock)

Deadlock은 앞선 OOM/CPU와 달리 **프로세스가 죽지 않고 살아서 멈추는(Hang)** 현상입니다.

> **주의**: `CPU_MAX_OCCUPY`는 반드시 안전 범위(`50` 이하, 예: `30`)로 유지해야 합니다. `CPU_MAX_OCCUPY=100`으로 두면 `agent-leak-app-x86`이 경고문만 출력한 뒤 Deadlock 대신 **CPU 과점유(`[CpuWorker]`) 시나리오를 먼저 실행**하며, After(`MULTI_THREAD_ENABLE=false`)에서도 정상 모니터링(`[Healthy System Monitoring]`) 대신 CPU 과점유로 진입합니다.

#### 1) Before 실행 (`MULTI_THREAD_ENABLE=true`, 데드락 재현)

**[터미널 1]**

```bash
cd ~/agent
cat << 'EOF' > .env.deadlock_before
AGENT_HOME=/home/agentuser/agent
AGENT_PORT=15034
AGENT_UPLOAD_DIR=${AGENT_HOME}/upload_files
AGENT_KEY_PATH=${AGENT_HOME}/api_keys
AGENT_LOG_DIR=${AGENT_HOME}/logs
MEMORY_LIMIT=512
CPU_MAX_OCCUPY=30
MULTI_THREAD_ENABLE=true
EOF

set -a; source ~/agent/.env.deadlock_before; set +a
./agent-leak-app-x86 2>&1 | tee "$AGENT_LOG_DIR/app_deadlock_before.log"
```

터미널 1의 로그 출력이 어느 순간 더 이상 올라오지 않고 멈춘 것처럼 보이면, 터미널 2에서 아래 순서대로 진단합니다.

**[터미널 2] Deadlock 4종 진단 명령어**

```bash
# 1) 프로세스(PID)가 종료되지 않고 여전히 살아있는지 확인
ps -ef | grep agent-leak-app | grep -v grep

# 2) 프로세스 내부의 개별 스레드(LWP) 상태와 대기 커널 함수(wchan) 확인
PID=$(pgrep -f '[a]gent-leak-app-x86' | tail -n 1)
ps -L -p "$PID" -o pid,lwp,nlwp,%cpu,%mem,stat,wchan:24,comm

# 3) 스레드별 CPU/메모리 변화가 0%로 정체되어 있는지 실시간 확인 (q로 종료)
top -H -p "$PID"

# 4) 프로세스-스레드 계층 트리 구조 확인
pstree -p "$PID"

# 5) 마지막 로그 지점(WAITING / BLOCKED 등) 확인
tail -n 30 "$AGENT_LOG_DIR/app_deadlock_before.log"
grep -nE "WAITING|BLOCKED|Lock|Deadlock" "$AGENT_LOG_DIR/app_deadlock_before.log"
```

**각 명령어 및 옵션이 증명하는 것**:
- `ps -ef | grep agent-leak-app | grep -v grep`:
  - `-e`: 시스템의 모든 프로세스 출력, `-f`: 전체 형식(`UID`, `PID`, `PPID`, `CMD` 등) 출력
  - `grep -v grep`: `grep` 명령어 자체가 검색 결과에 잡히는 것을 제외(`-v`, invert match) → **PID가 살아있음을 증명**
- `pgrep -f '[a]gent-leak-app-x86' | tail -n 1`:
  - `[a]` 정규식 기법으로 `pgrep` 자기 자신이나 `bash -c` 같은 셸 래퍼 명령줄이 오탐되는 것을 방지하고, `tail -n 1`로 부모 로더가 아닌 실제 자식 워커 PID를 선택합니다.
- `ps -L -p "$PID" -o pid,lwp,nlwp,%cpu,%mem,stat,wchan:24,comm`:
  - `-L`: 프로세스 안의 모든 **스레드(LWP, Light Weight Process)**를 줄 단위로 펼쳐서 보여줍니다.
  - `stat`: `SNl` 상태(`S` = Interruptible Sleep, `N` = `nice=10` 낮은 우선순위, `l` = 멀티스레드)로 멈춰 있는지 확인합니다.
  - `wchan:24`: 스레드가 커널 안의 어떤 대기 지점(실제 테스트에서는 `futex_wait`, 락 대기)에서 잠들어 있는지 최대 24글자로 보여줍니다.
- `top -H -p "$PID"`:
  - `-H` (`--threads`): 프로세스 1줄 대신 **내부 스레드 각각**의 CPU 사용률(`0.0%`) 변화를 실시간으로 보여줍니다.
- `pstree -p "$PID"`:
  - `-p`: 프로세스와 하위 스레드/자식 프로세스 계층을 PID와 함께 트리 그림으로 보여줍니다.
- `tail -n 30 <파일>`: 파일의 마지막 30줄만 출력합니다.

**[교착상태 프로세스 강제 종료]**

데드락에 걸린 프로세스는 일반 종료 신호(`SIGTERM`)에 반응하지 않을 수 있으므로 단계적으로 종료합니다. (참고: 이번 실습 바이너리는 `kill "$PID"`(`SIGTERM`)만으로도 정상 종료되며, 안 죽을 때를 대비한 절차가 `kill -9`입니다.)

```bash
# 1단계: 정상 종료 요청 (SIGTERM = 15) 전송 후 살아있는지 확인
kill "$PID"
sleep 2
ps -p "$PID"

# 2단계: 여전히 살아있다면 즉시 강제 종료 (SIGKILL = 9)
kill -9 "$PID"
```

- `kill <PID>`: 기본 시그널 `SIGTERM`(15)을 보냅니다.
- `kill -9 <PID>`: 프로세스가 무시하거나 막을 수 없는 강제 종료 시그널 `SIGKILL`(9)을 커널에 직접 요청해 즉시 제거합니다.

#### 2) After 실행 (`MULTI_THREAD_ENABLE=false`, 데드락 회피 검증)

```bash
# [터미널 2] 이전 monitor.log 백업
mv "$AGENT_LOG_DIR/monitor.log" "$AGENT_LOG_DIR/monitor_deadlock_before.log" 2>/dev/null || true

# [터미널 1] 단일 스레드 모드로 변경해 재실행
cp ~/agent/.env.deadlock_before ~/agent/.env.deadlock_after
sed -i 's/MULTI_THREAD_ENABLE=true/MULTI_THREAD_ENABLE=false/' ~/agent/.env.deadlock_after

set -a; source ~/agent/.env.deadlock_after; set +a
./agent-leak-app-x86 2>&1 | tee "$AGENT_LOG_DIR/app_deadlock_after.log"
```

- 터미널 2에서 `ps -L -p "$(pgrep -f '[a]gent-leak-app-x86' | tail -n 1)"`로 스레드 수 변화와 로그가 멈추지 않고 계속 진행되는지 확인해 Before(`true` → Hang) vs After(`false` → 정상 진행)를 비교 기록합니다. (확인 후 `Ctrl+C`로 종료)

---

## 6단계: 보너스 과제 — 스케줄링 알고리즘 추론 실습

정상 동작 로그(예: `app_deadlock_after.log` 또는 `app_oom_before.log` 초반부, 혹은 멀티스레드 구간)에서 워커 스레드들이 어떤 순서로 실행되고 교체되는지 추출합니다.

```bash
# 스레드 작업 로그만 추출해 앞 40줄 확인
grep -E "Thread|Worker|Calculating|Started|Resumed" "$AGENT_LOG_DIR/app_deadlock_before.log" | head -n 40
```

**패턴 판별 기준**:
- **FCFS (First-Come, First-Served)**: 한 스레드가 `0% → 100%`까지 완전히 끝난 뒤에야 다음 스레드가 시작함
- **Priority (우선순위)**: 특정 이름/우선순위의 스레드가 다른 스레드들을 계속 제치고 먼저 완료됨
- **Round-Robin (라운드 로빈)**: `Thread-A(10%→20%) → Thread-B(10%→20%) → Thread-C(10%→20%) → Thread-A(30%)`처럼 **일정한 시간 간격으로 작업이 미완료 상태에서 번갈아 교체**됨

추론한 알고리즘에 맞춰 장단점(예: Round-Robin의 응답성 vs 컨텍스트 스위칭 오버헤드)과 적합한 서비스 유형(웹 서버/대화형 시스템 vs 배치 서버 vs 실시간 제어)을 보너스 리포트로 정리합니다.

---

## 7단계: 리눅스 명령어 & 옵션 빠른 사전 (Cheat Sheet)

| 분류 | 명령어 | 핵심 옵션과 쓰임새 |
| --- | --- | --- |
| **컨테이너 (OrbStack)** | `orb status` | OrbStack 엔진 상태 확인 (`orb start`로 시작) |
| | `docker ps -a` | `-a`: 중지된 것 포함 전체 컨테이너 목록 |
| | `docker run -it --name <이름> -v <로컬>:<컨테이너> -p <포트>:<포트> <이미지> bash` | `-i`: 입력 유지, `-t`: 터미널 할당, `-v`: 폴더 공유, `-p`: 포트 연결 |
| | `docker exec -it <이름> bash` | 실행 중인 컨테이너에 두 번째 터미널로 접속 |
| **패키지 · 계정 · 권한** | `apt-get update && apt-get install -y <패키지>` | 패키지 목록 갱신 후 자동 확인(`-y`) 설치 |
| | `useradd -m -s /bin/bash <계정>` | `-m`: 홈 디렉터리 생성, `-s`: 기본 쉘 지정 |
| | `su - <계정>` | `-`: 로그인 쉘로 환경변수까지 포함해 계정 전환 |
| | `mkdir -p <경로>` / `rm -r <경로>` | `-p`: 중간 상위 폴더까지 생성 / `-r`: 비어 있지 않은 디렉터리 재귀 삭제 |
| | `chmod +x <파일>` / `chmod 660 <파일>` | 기호(`+x`: 실행 추가) 또는 숫자(`r`=4, `w`=2, `x`=1) 방식으로 권한 변경 |
| | `chown -R <계정>:<그룹> <경로>` | `-R`: 현재 존재하는 하위 폴더/파일 소유권 일괄 변경 (새 파일은 생성자 소유) |
| **환경변수** | `export KEY=VALUE` | 자식 프로세스까지 변수 전달 |
| | `source <파일>` | 현재 쉘에서 변수 스크립트 적용 (서브쉘 방지) |
| | `set -a; source .env; set +a` | `-a`: 자동 export 켜기, `+a`: 끄기 |
| | `env \| grep -E "..."` | `-E`: 확장 정규표현식으로 환경변수 필터링 |
| **실행 · 로그 · 텍스트** | `<명령> 2>&1 \| tee <파일>` | `2>&1`: 에러도 출력에 합침, `tee`: 화면+파일 동시 기록 (`-a`: 이어쓰기) |
| | `cat -A <파일>` | 숨겨진 제어 문자·줄바꿈 확인 (`^M`은 `\r` 오류, `$`만 보이면 정상 LF) |
| | `grep -nE "A\|B" <파일>` | `-n`: 줄 번호 표시, `-E`: OR 조건 등 확장 정규식, `-v`: 제외 |
| | `tail -n 30 <파일>` / `tail -f <파일>` | `-n`: 끝 30줄 출력, `-f`: 실시간 로그 추적 |
| | `sed -i 's/이전/이후/' <파일>` | `-i`: 파일 내용 바로 치환 |
| **관제 · 진단 · 종료** | `pgrep -f '[a]gent-leak-app-x86' \| tail -n 1` | `-f`: 전체 명령줄 검색, `[a]`: 자기 자신/셸 오탐 방지, `tail -n 1`: 실제 자식 워커 PID 선택 |
| | `ps -ef` | 전체 프로세스 목록 (`PID`, `PPID`, `CMD`) |
| | `ps -L -p <PID> -o pid,lwp,%cpu,%mem,rss,stat,wchan:24,comm` | `-L`: 스레드 단위 조회, `-o`: 출력 컬럼 지정 (`rss`는 KB) |
| | `top -p <PID>` / `top -H -p <PID>` / `top -b -n 5 -d 2` | `-H`: 스레드 보기, `-b`: 텍스트 배치 출력, `-n`: 횟수, `-d`: 간격(초) |
| | `pstree -p <PID>` | 프로세스/스레드 계층 트리 + PID 표시 |
| | `ss -tulpn` | TCP/UDP LISTEN 포트와 점유 프로세스 숫자 출력 |
| | `watch -n 3 <명령>` | 3초마다 명령 반복 실행하며 화면 갱신 |
| | `kill <PID>` / `kill -9 <PID>` | `SIGTERM`(15) 정상 종료 요청 / `SIGKILL`(9) 강제 종료 |
