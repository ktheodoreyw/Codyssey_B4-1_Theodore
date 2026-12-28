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
