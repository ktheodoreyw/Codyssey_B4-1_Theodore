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
