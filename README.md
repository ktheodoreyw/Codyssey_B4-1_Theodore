# [B4-1] 컴퓨터가 알아서 자기 상태를 점검하게 만들기

## 1. 프로젝트 개요

### 과제 배경

1. 서버에 장애가 났을 때 기록이 없으면 원인을 감으로 찾아야 함
2. 이러한 문제를 해결하기 위해 본 과제를 통해 리눅스 서버의 보안과 권한을 설정하고, 앱의 상태를 주기적으로 점검해 로그로 남기는 환경을 구축함
3. 이를 통해 컴퓨터가 스스로 자신의 상태를 점검할 수 있도록 해 관리자가 장애 상황에 대한 트러블 슈팅을 할 수 있게 함

### 과제 목표

1. SSH와 방화벽으로 서버에 들어오는 길을 필요한 만큼만 열기
2. 계정과 그룹을 역할별로 나누고, 디렉토리마다 접근할 수 있는 범위를 정의
3. 제공된 앱을 일반 계정으로 실행
4. `monitor.sh`가 프로세스, 포트, 방화벽, CPU, 메모리, 디스크를 점검해 기록
5. cron이 `monitor.sh`를 주기적으로 실행
6. 로그 통계(`report.sh`)와 오래된 로그 정리(`log_retention.sh`)를 자동화

- **환경:** Windows 11의 WSL2, Ubuntu 22.04.5 LTS (2026-12-28 수행). 준비 과정: [0-1](evidence/0-1-distro.txt), [0-2](evidence/0-2-systemd-home.txt), [0-3](evidence/0-3-packages.txt)
- **계정:** 설정은 sudo 권한이 있는 관리용 계정 `labadmin`으로 하고, 앱과 스크립트는 과제에서 정한 일반 계정으로 실행

### 주요 개념 및 용어 설명

| 용어 | 설명 |
|---|---|
| SSH | 네트워크로 다른 컴퓨터에 접속해 명령을 실행하는 암호화된 통신 방법 |
| root와 sudo | root는 모든 권한을 가진 관리자 계정 |
| sudo | `sudo`는 허락된 일반 계정이 명령 하나를 root 권한으로 실행하도록 하는 명령어 |
| 포트 | 한 컴퓨터 안에서 통신할 프로그램을 구분하는 번호 |
| LISTEN | 포트 번호로 연결을 기다리는 상태 |
| 방화벽 | 어떤 연결을 받고 막을지 정하는 역할 수행 |
| UFW | Ubuntu의 기본 방화벽 관리 도구 |
| Ubuntu | 리눅스 커널 위에 패키지 관리자, 기본 데스크톱 환경, 설치·설정 도구를 묶어 바로 쓸 수 있게 만든 배포판 |
| 최소 권한 원칙 | 계정마다 맡은 일에 필요한 만큼만 권한을 주는 원칙 |
| ACL | 소유자, 그룹, 나머지로 나누는 기본 권한에 더해, 특정 사용자나 그룹의 권한을 따로 정하는 기능 |
| setgid | 디렉토리에 설정하면, 안에 새로 만든 파일이 디렉토리의 그룹을 물려받음 |
| 환경 변수 | 프로그램 밖에서 정해 주는 설정값으로 이를 통해 경로나 포트를 프로그램을 고치지 않고 바꿀 수 있음 |
| 프로세스 | 실행 중인 프로그램 |
| PID | 프로세스마다 붙는 번호 |
| Health Check | 서비스가 살아 있는지 확인하는 점검(본 과제에서는 프로세스와 포트 점검을 의미) |
| 종료 코드 | 명령이 끝날 때 남기는 숫자. 0은 정상, 나머지는 실패를 의미(`exit 1`은 실패로 끝낸다는 뜻) |
| cron | 정해진 시각마다 명령을 실행해 주는 리눅스 서비스 |
| 로그 회전 | 로그 파일이 커지면 새 파일로 바꾸고, 오래된 파일부터 지우는 관리 방법(`logrotate`가 수행) |

### 평가 항목과 증거

| # | 확인할 내용 | 결과 | 내역 | 원본 |
|---|---|---|---|---|
| 1 | SSH 포트 20022, root 원격 접속 차단 | 충족 | [5.1](#51-ssh-포트-변경과-root-접속-차단) | [1-1](evidence/1-1-ssh-port.txt), [1-2](evidence/1-2-root-block.txt), [2-4](evidence/2-4-ssh-key.txt) |
| 2 | 방화벽 활성화, 20022·15034/tcp만 허용 | 충족 | [5.2](#52-방화벽) | [1-3](evidence/1-3-firewall.txt) |
| 3 | 계정 3개와 그룹 2개 | 충족 | [5.3](#53-계정과-그룹) | [2-1](evidence/2-1-accounts.txt) |
| 4 | 디렉토리 구조와 권한(ACL) | 충족 | [5.4](#54-디렉토리와-권한) | [2-2](evidence/2-2-directories.txt), [2-3](evidence/2-3-permissions-acl.txt) |
| 5 | Boot Sequence 5단계 [OK], Agent READY | 충족 | [5.5](#55-앱-실행-환경) | [3-1](evidence/3-1-env.txt), [3-2](evidence/3-2-key-file.txt), [3-3](evidence/3-3-app-boot.txt), [3-4](evidence/3-4-port.txt) |
| 6 | monitor.sh 점검 결과, 비정상일 때 exit 1 | 충족 | [5.6](#56-monitorsh) | [4-1](evidence/4-1-monitor-file.txt), [4-2](evidence/4-2-health-check.txt), [4-3](evidence/4-3-firewall-check.txt), [4-4](evidence/4-4-resources.txt) |
| 7 | monitor.log 누적, 10MB/10개 관리 | 충족 | [5.7](#57-monitorlog와-용량-관리) | [4-5](evidence/4-5-monitor-log.txt), [4-6](evidence/4-6-log-rotation.txt) |
| 8 | cron 매분 실행과 자동 증가 | 충족 | [5.8](#58-cron-자동-실행) | [5-1](evidence/5-1-crontab.txt), [5-2](evidence/5-2-cron-auto.txt) |
| 보너스 1 | report.sh 통계와 구간 지정 | 완료 | [5.9](#59-보너스-1-reportsh) | [6-1](evidence/6-1-report.txt), [6-2](evidence/6-2-report-range.txt) |
| 보너스 2 | 7일 압축·이동, 30일 삭제, 예외 처리 | 완료 | [5.10](#510-보너스-2-log_retentionsh) | [7-1](evidence/7-1-archive.txt), [7-2](evidence/7-2-delete-old.txt), [7-3](evidence/7-3-safe-exit.txt), [7-4](evidence/7-4-retention-cron.txt) |

## 2. 목차

- [1. 프로젝트 개요](#1-프로젝트-개요)
  - [과제 내용 개요](#과제-내용-개요)
  - [주요 개념 및 용어 설명](#주요-개념-및-용어-설명)
  - [평가 항목과 증거](#평가-항목과-증거)
- [2. 목차](#2-목차)
- [3. 디렉토리 구조](#3-디렉토리-구조)
- [4. 기능 요구사항](#4-기능-요구사항)
- [5. 요구사항별 수행 내역](#5-요구사항별-수행-내역)
  - [5.1 SSH 포트 변경과 root 접속 차단](#51-ssh-포트-변경과-root-접속-차단)
  - [5.2 방화벽](#52-방화벽)
  - [5.3 계정과 그룹](#53-계정과-그룹)
  - [5.4 디렉토리와 권한](#54-디렉토리와-권한)
  - [5.5 앱 실행 환경](#55-앱-실행-환경)
  - [5.6 monitor.sh](#56-monitorsh)
  - [5.7 monitor.log와 용량 관리](#57-monitorlog와-용량-관리)
  - [5.8 cron 자동 실행](#58-cron-자동-실행)
  - [5.9 보너스 1: report.sh](#59-보너스-1-reportsh)
  - [5.10 보너스 2: log_retention.sh](#510-보너스-2-log_retentionsh)
- [6. 자동화 스크립트 소스코드](#6-자동화-스크립트-소스코드)
  - [6.1 monitor.sh](#61-monitorsh)
  - [6.2 report.sh](#62-reportsh)
  - [6.3 log_retention.sh](#63-log_retentionsh)

## 3. 디렉토리 구조

**제출 저장소**

```text
.
├── README.md                # 이 문서
├── LICENSE
├── .gitignore               # 제공된 앱과 비밀 키 제외
├── .gitattributes           
├── scripts/                 # 자동화 스크립트
│   ├── monitor.sh
│   ├── report.sh            # 보너스 과제 1
│   └── log_retention.sh     # 보너스 과제 2
├── config/                  # 서버에 적용한 설정의 사본
│   ├── 10-codyssey.conf     # SSH
│   ├── agent-monitor        # sudo 규칙
│   ├── agent-app            # logrotate
│   ├── agent-admin.profile  # 환경 변수
│   └── agent-admin.cron     # crontab
└── evidence/                # 단계별 명령과 출력 원본
```

**서버**

```text
/home/agent-admin/agent-app/           # AGENT_HOME
├── agent-app-linux-x86                # 제공된 앱
├── upload_files/                      # 공유 디렉토리 (agent-common)
├── api_keys/                          # 보안 디렉토리 (agent-core)
│   └── secret.key
└── bin/                               # 스크립트 (agent-dev가 작성)
    ├── monitor.sh
    ├── report.sh
    └── log_retention.sh

/var/log/agent-app/                    # 로그 (agent-core)
├── agent_app.log                      # 앱이 직접 쓰는 로그
├── monitor.log                        # 매분 점검 기록
└── monitor_error.log                  # 점검 실패 기록

/var/log/monitor/agent-app/archive/    # 7일 지난 로그의 압축본 (agent-core)
```

## 4. 기능 요구사항

| 구분 | 요구사항 | 수행 내역 |
|---|---|---|
| 1. 기본 보안과 네트워크 | SSH 포트를 20022로 바꾸고 root 원격 로그인을 차단 | [5.1](#51-ssh-포트-변경과-root-접속-차단) |
| | UFW나 firewalld 중 하나를 켜고 TCP 20022, 15034만 허용 | [5.2](#52-방화벽) |
| 2. 계정, 그룹, 권한 | `agent-admin`, `agent-dev`, `agent-test` 계정과 `agent-common`, `agent-core` 그룹을 생성 | [5.3](#53-계정과-그룹) |
| | `upload_files`는 `agent-common`이, `api_keys`와 `/var/log/agent-app`은 `agent-core`만 읽고 쓰게 함 | [5.4](#54-디렉토리와-권한) |
| 3. 앱 실행 환경 | 환경 변수 5개와 키 파일을 준비 | [5.5](#55-앱-실행-환경) |
| | 일반 계정으로 실행해 Boot Sequence 5단계 [OK]와 `Agent READY`를 확인하고, 앱이 0.0.0.0:15034에서 LISTEN 상태가 되게 함 | [5.5](#55-앱-실행-환경) |
| 4. monitor.sh | 소유자 `agent-dev`, 그룹 `agent-core`, 권한 750으로 둠 | [5.6](#56-monitorsh) |
| | 프로세스나 포트가 비정상이면 `exit 1`로 끝냄 | [5.6](#56-monitorsh) |
| | 방화벽 비활성, CPU 20%·MEM 10%·DISK 80% 초과는 경고만 함 | [5.6](#56-monitorsh) |
| | 정해진 형식으로 `monitor.log`에 기록하고, 10MB씩 최대 10개만 유지 | [5.7](#57-monitorlog와-용량-관리) |
| 5. 자동 실행 | `agent-admin`의 crontab으로 매분 실행하고, 로그가 자동으로 쌓이는지 확인 | [5.8](#58-cron-자동-실행) |
| 보너스 1 | `monitor.log`의 평균, 최대, 최소, 샘플 수를 출력 | [5.9](#59-보너스-1-reportsh) |
| 보너스 2 | 7일 지난 로그를 압축해 옮기고, 30일 지난 아카이브를 삭제 | [5.10](#510-보너스-2-log_retentionsh) |

제약 사항: 자동화 스크립트는 Bash로만 작성하고, `sudo`는 필요할 때만 사용

## 5. 요구사항별 수행 내역

아래 출력은 `evidence/`에 있는 실제 출력에서 핵심만 옮긴 것으로 명령 앞의 계정 표시는 `$`로 줄였고, 뺀 곳은 `(생략)`으로 표시
원본에서는 PC 이름을 `<pc>`, Windows 계정 이름을 `<user>`로 가림

### 5.1 SSH 포트 변경과 root 접속 차단

**설정** ([config/10-codyssey.conf](config/10-codyssey.conf) → `/etc/ssh/sshd_config.d/`)

```text
Port 20022
PermitRootLogin no
PubkeyAuthentication yes
PasswordAuthentication no
KbdInteractiveAuthentication no
```

문법을 검사한 뒤 적용: `sudo sshd -t && sudo systemctl restart ssh`

**확인**

```text
$ sudo sshd -T | grep -E '^(port|permitrootlogin|passwordauthentication)'
port 20022
permitrootlogin no
passwordauthentication no

$ sudo ss -tlnp | grep sshd
LISTEN 0      128           0.0.0.0:20022      0.0.0.0:*    users:(("sshd",pid=1990,fd=3))
LISTEN 0      128              [::]:20022         [::]:*    users:(("sshd",pid=1990,fd=4))

$ ssh -p 20022 root@localhost
(생략)
root@localhost: Permission denied (publickey).
```

일반 계정 `agent-admin`은 등록한 키로 접속

```text
Dec 28 15:49:42 <pc> sshd[4661]: Accepted publickey for agent-admin from ::1 port 53136 ssh2: ED25519 SHA256:up3JXqzje8OEVeJfRAwfVetv7c3TaIdWVsCRtsnEZsg
```

**이유**

- **포트 변경:** 인터넷 전역에서 22번 포트만 골라 공격하는 봇, 스캐너, 자동화 스크립트로 인한 소음 및 불필요한 인증 시도를 크게 줄일 수 있으며 인증 핸드셰이크에 쓰이는 자원 비용을 낮춤
- **root 차단:** root는 거의 모든 리눅스에 있는 이름이라 공격자가 이미 알고 있으며, root 접속을 막으면 키뿐 아니라 어떤 계정이 있는지도 알아내야 함. `agent-admin`으로 들어오더라도 방화벽이나 SSH 설정은 바꿀 수 없어, 피해가 그 계정의 권한 안으로 제한됨
- **보완:** 모든 포트를 차례로 두드리면 20022번도 찾을 수 있으며, 그래서 포트 변경만 믿지 않고 비밀번호 로그인을 끄고 키로만 접속하게 함

### 5.2 방화벽

과제의 택1 중 Ubuntu의 기본 도구인 UFW를 선택

**설정:** 접속이 끊기지 않도록 허용 규칙을 먼저 넣고 마지막에 켬

```bash
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow 20022/tcp
sudo ufw allow 15034/tcp
sudo ufw enable
```

**확인**

```text
$ sudo ufw status verbose
Status: active
Logging: on (low)
Default: deny (incoming), allow (outgoing), disabled (routed)
New profiles: skip

To                         Action      From
--                         ------      ----
20022/tcp                  ALLOW IN    Anywhere
15034/tcp                  ALLOW IN    Anywhere
20022/tcp (v6)             ALLOW IN    Anywhere (v6)
15034/tcp (v6)             ALLOW IN    Anywhere (v6)
```

Windows에서 서버로 연결해 실제로 막히는지도 시험했으며, 15034는 앱을 켠 뒤의 결과

| 포트 | 방화벽 켜기 전 | 켠 후 |
|---|---|---|
| 20022 | 연결됨 | 연결됨 |
| 15034 | 앱 실행 전이라 거절됨 | 연결됨 |
| 9999 (허용하지 않은 포트) | 바로 거절됨 | 응답 없음 (방화벽이 버림) |

**이유:** 막을 포트를 하나씩 고르면, 빠뜨린 포트나 나중에 새로 열린 포트가 그대로 노출됨. 모두 막고 필요한 포트만 열면, 다른 프로그램이 포트를 열어도 밖에서 닿지 않음. 위 표의 9999번이 그 예로 공격자가 시도할 수 있는 입구도 SSH와 앱 두 개로 줄어듬

### 5.3 계정과 그룹

**설정**

```bash
sudo groupadd agent-common
sudo groupadd agent-core
sudo useradd -m -s /bin/bash -G agent-common,agent-core agent-admin
sudo useradd -m -s /bin/bash -G agent-common,agent-core agent-dev
sudo useradd -m -s /bin/bash -G agent-common agent-test
```

**확인**

```text
$ id agent-admin; id agent-dev; id agent-test
uid=1001(agent-admin) gid=1003(agent-admin) groups=1003(agent-admin),1001(agent-common),1002(agent-core)
uid=1002(agent-dev) gid=1004(agent-dev) groups=1004(agent-dev),1001(agent-common),1002(agent-core)
uid=1003(agent-test) gid=1005(agent-test) groups=1005(agent-test),1001(agent-common)
```

**이유:** 계정마다 권한을 주면 담당자가 바뀔 때마다 모든 디렉토리의 설정을 고쳐야 함. 그룹에 권한을 주면 계정을 그룹에 넣고 빼기만 하면 됨. 그룹이 둘인 것은 함께 쓰는 자료와 민감한 자료를 볼 사람이 다르기 때문임. 세 계정이 모두 `agent-common`에 속하고, 키와 로그를 다루는 운영·개발 계정만 `agent-core`에도 속함

### 5.4 디렉토리와 권한

`AGENT_HOME`은 `/home/agent-admin/agent-app`

| 디렉토리 | 소유자:그룹 | 권한 | 접근할 수 있는 계정 |
|---|---|---|---|
| `$AGENT_HOME/upload_files` | agent-admin:agent-common | 2770 + 기본 ACL | admin, dev, test |
| `$AGENT_HOME/api_keys` | agent-admin:agent-core | 2770 + 기본 ACL | admin, dev |
| `/var/log/agent-app` | agent-admin:agent-core | 2770 + 기본 ACL | admin, dev |
| `$AGENT_HOME/bin` | agent-dev:agent-core | 750 | dev(수정), admin(실행) |

**설정**

```bash
sudo mkdir -p /home/agent-admin/agent-app/{upload_files,api_keys,bin}
sudo mkdir -p /var/log/agent-app
sudo chown agent-admin:agent-common /home/agent-admin/agent-app{,/upload_files}
sudo chown agent-admin:agent-core /home/agent-admin/agent-app/api_keys /var/log/agent-app
sudo chown agent-dev:agent-core /home/agent-admin/agent-app/bin
sudo chmod 750 /home/agent-admin/agent-app{,/bin}
sudo chmod 2770 /home/agent-admin/agent-app/{upload_files,api_keys} /var/log/agent-app
sudo setfacl -m g:agent-common:x /home/agent-admin
sudo setfacl -d -m g:agent-common:rwx /home/agent-admin/agent-app/upload_files
sudo setfacl -d -m g:agent-core:rwx /home/agent-admin/agent-app/api_keys /var/log/agent-app
```

- `2770`의 `2`(setgid): 안에 새로 만든 파일이 폴더의 그룹을 물려받음
- 기본 ACL(`-d`): 누가 만들든 새 파일을 그룹이 읽고 쓸 수 있음
- 홈의 `g:agent-common:x`: `agent-dev`와 `agent-test`가 홈을 **지나갈 수만** 있고 목록은 볼 수 없음

**확인**

```text
$ sudo ls -ld /home/agent-admin{,/agent-app{,/upload_files,/api_keys,/bin}} /var/log/agent-app
drwxr-x---+ 3 agent-admin agent-admin  4096 Dec 28 08:17 /home/agent-admin
drwxr-x---  5 agent-admin agent-common 4096 Dec 28 08:17 /home/agent-admin/agent-app
drwxrws---+ 2 agent-admin agent-core   4096 Dec 28 08:17 /home/agent-admin/agent-app/api_keys
drwxr-x---  2 agent-dev   agent-core   4096 Dec 28 08:17 /home/agent-admin/agent-app/bin
drwxrws---+ 2 agent-admin agent-common 4096 Dec 28 08:17 /home/agent-admin/agent-app/upload_files
drwxrws---+ 2 agent-admin agent-core   4096 Dec 28 08:17 /var/log/agent-app

$ sudo getfacl -p /home/agent-admin /home/agent-admin/agent-app/{upload_files,api_keys} /var/log/agent-app
(생략)
# file: /var/log/agent-app
# owner: agent-admin
# group: agent-core
# flags: -s-
user::rwx
group::rwx
other::---
default:user::rwx
default:group::rwx
default:group:agent-core:rwx
default:mask::rwx
default:other::---
```

`agent-test`는 보안 디렉토리에 들어갈 수 없음. 반대로 `upload_files`에서는 `agent-test`가 만든 파일에 `agent-dev`가 이어서 쓸 수 있었음

```text
$ sudo -u agent-test ls /home/agent-admin/agent-app/api_keys
ls: cannot open directory '/home/agent-admin/agent-app/api_keys': Permission denied
$ sudo -u agent-test ls /var/log/agent-app
ls: cannot open directory '/var/log/agent-app': Permission denied
```

**이유:** 최소 권한 원칙은 맡은 일에 필요한 만큼만 권한을 주는 것으로 키가 새면 다른 사람이 그 키로 서비스를 쓸 수 있고, 로그에는 서버의 상태가 남음. 둘 다 테스트 담당인 `agent-test`에게는 필요하지 않음. 접근을 막아 두면 `agent-test` 계정이 뚫리거나 실수를 해도 키가 새거나 로그가 지워지지 않음

### 5.5 앱 실행 환경

**설정:** 환경 변수는 `agent-admin`의 `~/.profile`에 넣음([config/agent-admin.profile](config/agent-admin.profile)). 키 파일은 과제에서 준 내용으로 만듦

```text
$ sudo -iu agent-admin env | grep '^AGENT_' | sort
AGENT_HOME=/home/agent-admin/agent-app
AGENT_KEY_PATH=/home/agent-admin/agent-app/api_keys
AGENT_LOG_DIR=/var/log/agent-app
AGENT_PORT=15034
AGENT_UPLOAD_DIR=/home/agent-admin/agent-app/upload_files

$ sudo ls -l /home/agent-admin/agent-app/api_keys
total 4
-rw-rw----+ 1 agent-admin agent-core 19 Dec 28 16:34 secret.key
```

> **과제 문서와 다르게 한 점:** 문서의 `AGENT_KEY_PATH`는 파일 경로(`$AGENT_HOME/api_keys/secret.key`)지만, 폴더 경로로 설정함. 요구사항 문서대로 실행하면 제공된 앱이 2단계에서 `Key Path Mismatch. Expected: /home/agent-admin/agent-app/api_keys`를 내며 멈추기 때문임. 실패 화면은 [3-3 증거](evidence/3-3-app-boot.txt)의 [실패 3]에서 확인 가능

**확인:** 일반 계정 `agent-admin`으로 실행

```text
$ ./agent-app-linux-x86
>>> Starting Agent Boot Sequence...
[1/5] Checking User Account               [OK]
   ... Running as service user 'agent-admin' (uid=1001)
[2/5] Verifying Environment Variables     [OK]
   ... All required Envs correct
[3/5] Checking Required Files             [OK]
   ... Verified 'secret.key' with correct key string.
[4/5] Checking Port Availability          [OK]
   ... Port 15034 is available.
[5/5] Verifying Log Permission            [OK]
   ... Log directory is writable: /var/log/agent-app
------------------------------------------------------------
All Boot Checks Passed!
Agent READY
```

`Ctrl+C`로 정상 종료되는 것을 본 뒤, 로그아웃해도 계속 돌도록 `nohup`으로 다시 실행

```text
$ sudo ss -tlnp | grep ':15034 '
LISTEN 0      1             0.0.0.0:15034      0.0.0.0:*    users:(("agent-app-linux",pid=5159,fd=4))
```

**이유:** 경로와 포트를 프로그램 안에 적으면 환경이 바뀔 때마다 프로그램을 고쳐야 함. 환경 변수로 두면 같은 프로그램을 설정만 바꿔 실행할 수 있음. `~/.profile`에 적어 두면 로그인할 때마다 같은 값이 들어가므로, 매번 손으로 입력하다 생기는 실수도 없음. 값은 위의 `env` 명령으로 확인했고, 앱도 Boot Sequence 2단계에서 다시 검사함

### 5.6 monitor.sh

소스코드: [6.1](#61-monitorsh). 작성자 `agent-dev`만 고칠 수 있고, `agent-admin`은 그룹 권한으로 실행만 함

```text
$ sudo ls -l /home/agent-admin/agent-app/bin
total 12
-rwxr-x--- 1 agent-dev agent-core 1955 Dec 28 17:41 log_retention.sh
-rwxr-x--- 1 agent-dev agent-core 3080 Dec 28 17:11 monitor.sh
-rwxr-x--- 1 agent-dev agent-core 2195 Dec 28 17:36 report.sh
```

| 점검 | 방법 | 비정상일 때 |
|---|---|---|
| 프로세스 | `pgrep -n -x agent-app-linux` | `[ERROR]` 출력, `exit 1` |
| 포트 15034 | `ss -tln`에서 LISTEN 확인 | `[ERROR]` 출력, `exit 1` |
| 방화벽 | `ufw status`에서 `active` 확인 | `[WARNING]`만 출력 |
| CPU > 20% | `/proc/stat`을 1초 간격으로 두 번 읽어 계산 | `[WARNING]`만 출력 |
| MEM > 10% | `/proc/meminfo`로 계산 | `[WARNING]`만 출력 |
| DISK_USED > 80% | `df -P /` | `[WARNING]`만 출력 |

- 리눅스는 프로세스 이름을 15자까지만 저장함. 그래서 `agent-app-linux-x86`을 `agent-app-linux`로 찾음
- 이 앱은 부모와 자식 프로세스로 돌고 포트는 자식이 열기 때문에 `-n`(가장 최근 것)으로 자식의 PID를 기록
- `ufw status`에는 root 권한이 필요함. `agent-core`에 이 조회 명령 하나만 sudo로 허용함([config/agent-monitor](config/agent-monitor)). `agent-dev`가 `ufw disable`을 시도하면 거부됨
- 실패는 `monitor.log`가 아니라 `/var/log/agent-app/monitor_error.log`에 따로 남김. `monitor.log`의 형식이 깨지지 않게 하기 위한 조치

**정상 실행**

```text
====== SYSTEM MONITOR RESULT ======

[HEALTH CHECK]
Checking process 'agent-app-linux'... [OK] (PID: 5390)
Checking port 15034... [OK]
Checking firewall (ufw)... [OK]

[RESOURCE MONITORING]
CPU Usage : 1.4%
MEM Usage : 20.2%
DISK Used : 1%

[WARNING] MEM threshold exceeded (20.2% > 10%)

[INFO] Log appended: /var/log/agent-app/monitor.log
exit=0
```

**앱을 실제로 종료했을 때**

```text
[HEALTH CHECK]
[ERROR] process 'agent-app-linux' not running
exit=1
```

**포트가 열려 있지 않을 때** (쓰지 않는 15999를 점검하게 함)

```text
[HEALTH CHECK]
Checking process 'agent-app-linux'... [OK] (PID: 5159)
[ERROR] port 15999 not listening (PID:5159)
exit=1
```

**방화벽을 껐을 때와 CPU 부하를 주었을 때:** 경고만 나오고 둘 다 `exit=0`으로 끝남

```text
[WARNING] firewall (ufw) is inactive or could not be checked
[WARNING] CPU threshold exceeded (42.7% > 20%)
```

**이유:** 프로세스가 없거나 포트가 닫혀 있으면 서비스가 이미 멈춘 것임. 이때 `exit 1`로 끝내면 이 스크립트를 실행한 쪽에서 실패를 구분할 수 있고, 정상 기록에 의미 없는 값이 섞이지 않음. 방화벽 비활성이나 임계값 초과는 위험 신호지만 앱은 아직 동작함. 여기서 끝내 버리면 정작 문제가 시작되는 순간의 CPU와 메모리 기록이 남지 않음. 그래서 경고만 하고 기록을 계속함

### 5.7 monitor.log와 용량 관리

**누적 기록**

```text
$ sudo tail -n 5 /var/log/agent-app/monitor.log
[2026-12-28 17:29:02] PID:5390 CPU:2.9% MEM:20.4% DISK_USED:1%
[2026-12-28 17:30:03] PID:5390 CPU:4.2% MEM:20.1% DISK_USED:1%
[2026-12-28 17:31:02] PID:5390 CPU:1.9% MEM:20.2% DISK_USED:1%
[2026-12-28 17:32:02] PID:5390 CPU:3.2% MEM:20.2% DISK_USED:1%
[2026-12-28 17:33:02] PID:5390 CPU:3.8% MEM:20.3% DISK_USED:1%
```

**용량 관리:** `logrotate`를 사용([config/agent-app](config/agent-app) → `/etc/logrotate.d/`).

```text
/var/log/agent-app/monitor.log /var/log/agent-app/monitor_error.log {
    su agent-admin agent-core
    size 10M
    rotate 9
    extension .log
    missingok
    notifempty
    create 0660 agent-admin agent-core
}
```

- `size 10M`: 회전할 때 10MB를 넘은 파일만 새 파일로 변경
- `rotate 9`: 백업 9개와 현재 파일 1개로 모두 10개
- 회전은 시스템의 `logrotate.timer`가 하루 한 번(0시) 실행하며, 매분 기록해도 하루에 약 0.1MB라서, 하루 사이에 10MB를 크게 넘지 않음

**동작 확인:** 실제 로그에 가짜 데이터를 넣지 않으려고, 임시 폴더에 같은 규칙을 적용

```text
$ sudo ls -l /tmp/rotate-demo
total 101412
-rw-rw---- 1 agent-admin agent-core 11534345 Dec 28 17:26 monitor.1.log
(생략)
-rw-rw---- 1 agent-admin agent-core 11534344 Dec 28 17:26 monitor.9.log
-rw-rw---- 1 agent-admin agent-core        0 Dec 28 17:26 monitor.log
$ sudo ls /tmp/rotate-demo | wc -l
10
```

**이유**

- **형식 고정:** 값의 위치가 항상 같아야 `report.sh` 같은 스크립트가 값을 꺼낼 수 있음. 시각이 맨 앞에 있어 문제가 생긴 시점도 찾기 쉬움
- **`>>` 사용:** `>`는 파일을 비우고 새로 쓰므로 매분 마지막 한 줄만 남음. `>>`는 뒤에 덧붙이므로 기록이 쌓임
- **용량 제한:** 로그가 계속 쌓이면 디스크가 가득 차 앱과 서버까지 멈출 수 있음. 10MB씩 10개로 제한하면 `monitor.log`가 쓰는 공간은 약 100MB를 넘지 않고, 가장 오래된 기록부터 지워짐

### 5.8 cron 자동 실행

**설정:** `agent-admin`의 crontab에 등록([config/agent-admin.cron](config/agent-admin.cron))

```text
$ sudo -u agent-admin crontab -l
* * * * * /home/agent-admin/agent-app/bin/monitor.sh >/dev/null 2>&1
30 0 * * * /home/agent-admin/agent-app/bin/log_retention.sh 2>&1 | logger -t log_retention
```

cron은 `~/.profile`을 읽지 않으므로 `monitor.sh`는 환경 변수가 없으면 스크립트 안의 기본값을 사용

**확인:** 손대지 않고 2분을 기다리자 6줄에서 8줄로 늘어남. [5.7](#57-monitorlog와-용량-관리)의 로그 시각은 아래 cron 실행 기록과 맞음.

```text
Mon Dec 28 17:31:00 KST 2026
6 /var/log/agent-app/monitor.log
Mon Dec 28 17:33:00 KST 2026
8 /var/log/agent-app/monitor.log

$ grep 'CRON.*agent-admin.*monitor.sh' /var/log/syslog | tail -n 3
Dec 28 17:31:01 <pc> CRON[6681]: (agent-admin) CMD (/home/agent-admin/agent-app/bin/monitor.sh >/dev/null 2>&1)
Dec 28 17:32:01 <pc> CRON[6707]: (agent-admin) CMD (/home/agent-admin/agent-app/bin/monitor.sh >/dev/null 2>&1)
Dec 28 17:33:01 <pc> CRON[6737]: (agent-admin) CMD (/home/agent-admin/agent-app/bin/monitor.sh >/dev/null 2>&1)
```

**이유:** 장애는 사람이 보고 있지 않은 시간에도 발생할 수 있음. 사람이 직접 확인하면 빠뜨리거나 간격이 달라지지만, cron은 매분 같은 방법으로 기록함. 일정한 간격의 기록이 있어야 언제부터 이상했는지 거슬러 찾을 수 있음. root가 아닌 `agent-admin`으로 실행한 것은, 스크립트에 문제가 있어도 피해를 그 계정의 권한 안으로 제한하기 위함

### 5.9 보너스 1: report.sh

소스코드: [6.2](#62-reportsh). `monitor.log`의 평균, 최대, 최소, 샘플 수를 출력하며, 시작과 끝 시각을 주면 그 구간만 계산함

```text
$ sudo -u agent-admin /home/agent-admin/agent-app/bin/report.sh "2026-12-28 17:30" "2026-12-28 17:33"
====== STATISTICS REPORT ======
[CPU]
  Average : 3.3%
  Maximum : 4.2% at 2026-12-28 17:30:03
  Minimum : 1.9% at 2026-12-28 17:31:02
[Memory]
  Average : 20.2%
  Maximum : 20.3% at 2026-12-28 17:33:02
  Minimum : 20.1% at 2026-12-28 17:30:03
[Disk]
  Average : 1.0%
  Maximum : 1.0% at 2026-12-28 17:30:03
  Minimum : 1.0% at 2026-12-28 17:30:03
[Samples]
  Data Points: 4 samples
  Period     : 2026-12-28 17:30:03 ~ 2026-12-28 17:33:02
```

- 끝 시각에 초를 적지 않으면 그 1분을 모두 포함
- 없는 날짜(`2026-02-31`)나 기록이 없는 구간을 주면 알림을 내고 `exit 1`로 끝남

### 5.10 보너스 2: log_retention.sh

소스코드: [6.3](#63-log_retentionsh). `logrotate`는 크기로, 이 스크립트는 시간으로 로그를 관리

| 대상 | 처리 | 시험 결과 |
|---|---|---|
| `/var/log/agent-app/*.log` 중 7일 이상 지난 것 | 아카이브로 옮겨 압축 | 6일은 남고 7일, 8일은 이동 |
| `/var/log/monitor/agent-app/archive/*.gz` 중 30일 이상 지난 것 | 삭제 | 29일은 남고 30일, 31일은 삭제 |
| 처리할 파일이 없음 | 0개로 보고 | `archived: 0, deleted: 0` |
| 아카이브 폴더가 없거나 쓰기 권한이 없음 | 경고만 하고 종료 | 옮길 파일이 그대로 남음 |

```text
[ARCHIVE] /var/log/agent-app/demo-day7.log -> /var/log/monitor/agent-app/archive/demo-day7-20261221-174139.log.gz
[ARCHIVE] /var/log/agent-app/demo-day8.log -> /var/log/monitor/agent-app/archive/demo-day8-20261220-174139.log.gz
[DELETE] /var/log/monitor/agent-app/archive/demo-old31.log.gz
[DELETE] /var/log/monitor/agent-app/archive/demo-old30.log.gz
[WARNING] directory not found or not accessible: /var/log/monitor/agent-app/none
[WARNING] no permission: /var/log/monitor/agent-app
```

- `logrotate`의 백업 이름은 번호가 계속 바뀌므로, 옮길 때 마지막 기록 시각을 이름에 붙여 겹치지 않게 함
- 매일 0시 30분에 실행하도록 cron에 등록했고, 결과는 `logger`로 `/var/log/syslog`에 남김

## 6. 자동화 스크립트 소스코드

서버에서 실행 중인 파일과 같은 내용으로 세 파일 모두 `agent-dev`가 작성했고 권한은 750

| 파일 | 하는 일 | 실행 |
|---|---|---|
| [monitor.sh](scripts/monitor.sh) | 상태를 점검하고 `monitor.log`에 기록 | cron, 매분 |
| [report.sh](scripts/report.sh) | `monitor.log`의 통계 출력 | 필요할 때 직접 |
| [log_retention.sh](scripts/log_retention.sh) | 오래된 로그를 압축, 이동, 삭제 | cron, 매일 0시 30분 |

### 6.1 monitor.sh

```bash
#!/bin/bash
# monitor.sh - agent-app 상태를 점검하고 결과를 로그에 남긴다.
# 작성자는 agent-dev, 실행자는 agent-admin(cron)이다.

# 설정: 환경 변수가 없으면(cron) :- 뒤의 기본값을 쓴다.
AGENT_PORT="${AGENT_PORT:-15034}"
AGENT_LOG_DIR="${AGENT_LOG_DIR:-/var/log/agent-app}"
PROC_NAME="agent-app-linux"
LOG_FILE="$AGENT_LOG_DIR/monitor.log"
ERROR_LOG="$AGENT_LOG_DIR/monitor_error.log"
CPU_LIMIT=20
MEM_LIMIT=10
DISK_LIMIT=80

echo "====== SYSTEM MONITOR RESULT ======"

# 오류를 화면과 오류 로그에 남기고 exit 1로 끝낸다.
fail() {
  echo "[ERROR] $1"
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] ERROR $1" >> "$ERROR_LOG"
  exit 1
}

echo
echo "[HEALTH CHECK]"

# 프로세스: 이름이 정확히 같은 것 중 가장 최근 것(자식)의 PID
PID=$(pgrep -n -x "$PROC_NAME")
[ -n "$PID" ] || fail "process '$PROC_NAME' not running"
echo "Checking process '$PROC_NAME'... [OK] (PID: $PID)"

# 포트: LISTEN 상태인 TCP 포트 중에 있는지 확인
ss -tln | grep -q ":$AGENT_PORT " || fail "port $AGENT_PORT not listening (PID:$PID)"
echo "Checking port $AGENT_PORT... [OK]"

# 방화벽: 꺼져 있거나 확인할 수 없으면 경고만 하고 계속한다.
if sudo -n /usr/sbin/ufw status 2>/dev/null | grep -q '^Status: active'; then
  echo "Checking firewall (ufw)... [OK]"
else
  echo "[WARNING] firewall (ufw) is inactive or could not be checked"
fi

# CPU: 부팅 후 누적값을 1초 간격으로 두 번 읽고, 그 차이로 사용률을 구한다.
read_cpu() {
  local user nice system idle iowait irq softirq steal
  read -r _ user nice system idle iowait irq softirq steal _ < /proc/stat
  CPU_IDLE=$((idle + iowait))
  CPU_TOTAL=$((user + nice + system + idle + iowait + irq + softirq + steal))
}
read_cpu
idle1=$CPU_IDLE
total1=$CPU_TOTAL
sleep 1
read_cpu
CPU=$(awk -v idle=$((CPU_IDLE - idle1)) -v total=$((CPU_TOTAL - total1)) \
  'BEGIN { printf "%.1f", (1 - idle / total) * 100 }')

# 메모리: 전체에서 새 프로그램이 쓸 수 있는 양(MemAvailable)을 뺀 비율
MEM=$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} END {printf "%.1f", (t-a)/t*100}' /proc/meminfo)

# 디스크: 루트(/) 파티션 사용률의 숫자 부분
DISK=$(df -P / | awk 'NR==2 {sub("%", "", $5); print $5}')

echo
echo "[RESOURCE MONITORING]"
echo "CPU Usage : ${CPU}%"
echo "MEM Usage : ${MEM}%"
echo "DISK Used : ${DISK}%"
echo

# 임계값: 넘으면 경고만 출력한다. Bash는 소수를 비교하지 못해 awk로 비교한다.
warn_if_over() {
  if awk -v value="$2" -v limit="$3" 'BEGIN { exit !(value > limit) }'; then
    echo "[WARNING] $1 threshold exceeded ($2% > $3%)"
  fi
}
warn_if_over "CPU" "$CPU" "$CPU_LIMIT"
warn_if_over "MEM" "$MEM" "$MEM_LIMIT"
warn_if_over "DISK_USED" "$DISK" "$DISK_LIMIT"

# 로그: 정해진 형식의 한 줄을 뒤에 추가한다. 쓰지 못하면 오류로 끝낸다.
echo "[$(date '+%Y-%m-%d %H:%M:%S')] PID:$PID CPU:${CPU}% MEM:${MEM}% DISK_USED:${DISK}%" >> "$LOG_FILE" \
  || fail "cannot write $LOG_FILE"
echo
echo "[INFO] Log appended: $LOG_FILE"
```

### 6.2 report.sh

<details>
<summary>코드 펼치기</summary>

```bash
#!/bin/bash
# report.sh - monitor.log의 CPU, 메모리, 디스크 통계를 출력한다.
# 사용법: report.sh ["시작 시각" ["끝 시각"]]  시각은 "YYYY-MM-DD HH:MM" 또는 초까지

AGENT_LOG_DIR="${AGENT_LOG_DIR:-/var/log/agent-app}"
LOG_FILE="$AGENT_LOG_DIR/monitor.log"

die() {
  echo "[ERROR] $1" >&2
  exit 1
}

# 시각을 초까지 맞추고, 실제로 있는 시각인지 확인한다. $2는 초를 생략했을 때 넣을 값
normalize() {
  local t="$1"
  [ -z "$t" ] && return 0
  [ "${#t}" -eq 16 ] && t="$t:$2"
  [ "$(date -d "$t" '+%Y-%m-%d %H:%M:%S' 2>/dev/null)" = "$t" ] \
    || die "invalid time '$1' (use YYYY-MM-DD HH:MM)"
  echo "$t"
}
START=$(normalize "$1" 00) || exit 1
END=$(normalize "$2" 59) || exit 1

[ -r "$LOG_FILE" ] || die "cannot read $LOG_FILE"

awk -v start="$START" -v end="$END" '
  # 지정 형식이 아닌 줄은 세기만 하고 건너뛴다.
  !/^\[....-..-.. ..:..:..\] PID:[0-9]+ CPU:[0-9.]+% MEM:[0-9.]+% DISK_USED:[0-9]+%$/ { bad++; next }
  {
    # 시각은 자릿수가 고정이라 글자 순서로 비교해도 시간 순서와 같다.
    at = substr($0, 2, 19)
    if ((start != "" && at < start) || (end != "" && at > end)) next
    for (i = 4; i <= 6; i++) {          # 4=CPU, 5=MEM, 6=DISK_USED
      split($i, part, ":")
      value = part[2] + 0               # "2.4%" -> 2.4
      sum[i] += value
      if (n == 0 || value > max[i]) { max[i] = value; max_at[i] = at }
      if (n == 0 || value < min[i]) { min[i] = value; min_at[i] = at }
    }
    if (n == 0) first = at
    last = at
    n++
  }
  END {
    if (n == 0) { print "[WARNING] no samples to report"; exit 1 }
    name[4] = "CPU"; name[5] = "Memory"; name[6] = "Disk"
    print "====== STATISTICS REPORT ======"
    for (i = 4; i <= 6; i++) {
      printf "[%s]\n", name[i]
      printf "  Average : %.1f%%\n", sum[i] / n
      printf "  Maximum : %.1f%% at %s\n", max[i], max_at[i]
      printf "  Minimum : %.1f%% at %s\n", min[i], min_at[i]
    }
    print "[Samples]"
    printf "  Data Points: %d samples\n", n
    printf "  Period     : %s ~ %s\n", first, last
    if (bad > 0) printf "[WARNING] skipped %d malformed line(s)\n", bad
  }
' "$LOG_FILE"
```

</details>

### 6.3 log_retention.sh

<details>
<summary>코드 펼치기</summary>

```bash
#!/bin/bash
# log_retention.sh - 7일 지난 로그를 아카이브로 옮겨 압축하고, 30일 지난 아카이브를 지운다.
# 작성자는 agent-dev, 실행자는 agent-admin(cron)이다.

AGENT_LOG_DIR="${AGENT_LOG_DIR:-/var/log/agent-app}"
ARCHIVE_DIR="${ARCHIVE_DIR:-/var/log/monitor/agent-app/archive}"
cd /  # 실행한 위치를 볼 권한이 없어도 find가 경고를 내지 않게 한다

# 폴더가 없거나 권한이 없으면 아무것도 바꾸지 않고 경고만 한 뒤 끝낸다.
for dir in "$AGENT_LOG_DIR" "$ARCHIVE_DIR"; do
  if [ ! -d "$dir" ]; then
    echo "[WARNING] directory not found or not accessible: $dir"
    exit 0
  fi
  if [ ! -r "$dir" ] || [ ! -w "$dir" ] || [ ! -x "$dir" ]; then
    echo "[WARNING] no permission: $dir"
    exit 0
  fi
done

moved=0
deleted=0

# 1) 7일 이상 지난 로그를 옮긴다. 이름에 마지막 기록 시각을 붙여 서로 겹치지 않게 한다.
while IFS= read -r -d '' file; do
  target="$ARCHIVE_DIR/$(basename "$file" .log)-$(date -r "$file" '+%Y%m%d-%H%M%S').log"
  if [ -e "$target" ] || [ -e "$target.gz" ]; then
    echo "[WARNING] already archived, skipped: $file"
  elif mv "$file" "$target"; then
    echo "[ARCHIVE] $file -> $target.gz"
    moved=$((moved + 1))
  else
    echo "[WARNING] could not move: $file"
  fi
done < <(find "$AGENT_LOG_DIR" -maxdepth 1 -type f -name '*.log' -mtime +6 -print0)

# 2) 아카이브 안의 압축되지 않은 로그를 압축한다. 지난번에 중단된 것도 함께 처리된다.
while IFS= read -r -d '' file; do
  gzip "$file" || echo "[WARNING] could not compress: $file"
done < <(find "$ARCHIVE_DIR" -maxdepth 1 -type f -name '*.log' -print0)

# 3) 30일 이상 지난 아카이브를 지운다. 압축해도 시각은 마지막 기록 때 그대로다.
while IFS= read -r -d '' file; do
  if rm "$file"; then
    echo "[DELETE] $file"
    deleted=$((deleted + 1))
  fi
done < <(find "$ARCHIVE_DIR" -maxdepth 1 -type f -name '*.gz' -mtime +29 -print0)

echo "[INFO] archived: $moved, deleted: $deleted"
```

</details>
