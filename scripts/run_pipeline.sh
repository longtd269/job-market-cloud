#!/usr/bin/env bash
# Chạy pipeline cho một ngày: ingest -> load -> dbt freshness -> dbt build.
# Cron gọi mỗi giờ từ 20:05 đến 23:05 (giờ VN). Mã thoát:
#   0  xong, hoặc ngày này đã xong từ lần trước
#   75 landing chưa có dữ liệu, lần sau thử lại (lần cuối trong ngày thì báo Discord)
#   1  lỗi thật, đã báo Discord
set -uo pipefail
APP_DIR="${APP_DIR:-$HOME/job-market-cloud}"
JMC_HOME="${JMC_HOME:-$HOME/.jmc}"
DBT_TARGET="${DBT_TARGET:-vm}"
LAST_HOUR="${LAST_HOUR:-23}" 
D="${1:-$(TZ=Asia/Ho_Chi_Minh date +%F)}"

STATE_DIR="$JMC_HOME/state"
LOG_DIR="$JMC_HOME/logs"
mkdir -p "$STATE_DIR" "$LOG_DIR"
LOG="$LOG_DIR/$D.log"
exec >>"$LOG" 2>&1     

log() { echo "$(date -Is) $*"; }

notify() {
    local url payload
    if ! url=$(gcloud secrets versions access latest --secret=discord-webhook 2>/dev/null); then
        log "WARN không lấy được webhook, bỏ qua thông báo"
        return 0
    fi
    payload=$(python -c 'import json, sys; print(json.dumps({"content": sys.argv[1]}))' "$1")
    curl -fsS -m 10 -H "Content-Type: application/json" -d "$payload" "$url" >/dev/null \
        || log "WARN gửi Discord thất bại"
}

fail() {
    log "FAIL $1 (exit $2)"
    notify "🔴 JobPulse $D: **$1** lỗi (exit $2) trên $(hostname). Log: $LOG"
    exit 1
}

exec 9>"$STATE_DIR/lock"
if ! flock -n 9; then
  log "Đang có lần chạy khác, bỏ qua"
  exit 0
fi

if [ -f "$STATE_DIR/done_$D" ]; then
  log "Ngày $D đã xong từ trước, bỏ qua"
  exit 0
fi

log "=== Bắt đầu pipeline ngày $D"
START=$(date +%s)
cd "$APP_DIR" || fail "cd $APP_DIR" 1
set -a; source .env; set +a
source .venv/bin/activate

for step in ingest load; do
    log "--- jmc.$step"
    python -m "jmc.$step" --date "$D"
    rc=$?
    if [ "$rc" -eq 75 ]; then
    log "NOT READY ở jmc.$step"
    if [ "$(TZ=Asia/Ho_Chi_Minh date +%-H)" -ge "$LAST_HOUR" ]; then
      notify "🟡 JobPulse $D: hết giờ mà landing vẫn chưa có dữ liệu. Laptop đã crawl và jmc.drop chưa?"
    fi
    exit 75
    elif [ "$rc" -ne 0 ]; then
        fail "jmc.$step" "$rc"
    fi
done

cd dbt || fail "cd dbt" 1
log "--- dbt source freshness"
dbt source freshness --target "$DBT_TARGET"; rc=$?
[ "$rc" -eq 0 ] || fail "dbt source freshness" "$rc"

log "--- dbt build"
dbt build --target "$DBT_TARGET"; rc=$?
[ "$rc" -eq 0 ] || fail "dbt build" "$rc"

touch "$STATE_DIR/done_$D"
ELAPSED=$(( $(date +%s) - START ))
log "=== Xong ngày $D trong ${ELAPSED}s"
notify "🟢 JobPulse $D: xong trong ${ELAPSED}s."

# Dọn log và cờ cũ hơn 30 ngày
find "$LOG_DIR" -name '*.log' -mtime +30 -delete
find "$STATE_DIR" -name 'done_*' -mtime +30 -delete
exit 0

