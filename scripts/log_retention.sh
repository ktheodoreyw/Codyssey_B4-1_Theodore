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
