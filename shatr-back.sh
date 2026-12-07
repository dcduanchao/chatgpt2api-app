#!/bin/sh
# macOS/Linux: sh shatr-back.sh [start.sh options]
set -eu
CDPATH= cd -P "$(dirname "$0")"
umask 077
run_dir="${CHATGPT2API_BACKGROUND_DIR:-$PWD/.background}"
mkdir -p "$run_dir"
pid_file="$run_dir/server.pid"
log_file="$run_dir/server.log"

if [ -f "$pid_file" ]; then
  pid=$(cat "$pid_file")
  case "$pid" in
    ''|*[!0-9]*) ;;
    *) if kill -0 "$pid" 2>/dev/null; then
         printf '服务已在后台运行，PID: %s\n' "$pid"
         grep -E '^(管理页面：|本机登录链接：|API Base URL：)' "$log_file" || true
         printf '日志：%s\n' "$log_file"
         exit 0
       fi ;;
  esac
fi

# Help must not create a background process.
for arg in "$@"; do
  case "$arg" in
    -h|--help) exec sh start.sh "$@" ;;
  esac
done

# Do not open a browser in background mode.
nohup sh start.sh "$@" --no-open </dev/null >"$log_file" 2>&1 &
pid=$!
printf '%s\n' "$pid" >"$pid_file"
printf '后台启动 PID: %s\n日志：%s\n' "$pid" "$log_file"

# The launcher prints the actual URLs (including custom ports and login token).
i=0
while [ "$i" -lt 60 ]; do
  if grep -q '^API Base URL：' "$log_file"; then
    grep -E '^(管理页面：|本机登录链接：|API Base URL：)' "$log_file"
    printf '管理服务已监听；API 后端可能仍在初始化，请查看日志。\n'
    exit 0
  fi
  if ! kill -0 "$pid" 2>/dev/null; then
    rm -f "$pid_file"
    printf '启动失败，请检查日志：%s\n' "$log_file" >&2
    tail -n 20 "$log_file" >&2
    exit 1
  fi
  sleep 1
  i=$((i + 1))
done
printf '进程仍在运行，尚未输出启动 URL。查看日志：%s\n' "$log_file"
