#!/bin/sh
# Stop the instance started by shatr-back.sh (macOS/Linux).
set -eu
CDPATH= cd -P "$(dirname "$0")"
pid_file="${CHATGPT2API_BACKGROUND_DIR:-$PWD/.background}/server.pid"
if [ ! -f "$pid_file" ]; then
  printf '没有后台服务 PID 文件。\n'
  exit 0
fi
pid=$(cat "$pid_file")
case "$pid" in
  ''|*[!0-9]*) printf 'PID 文件无效。\n' >&2; exit 1 ;;
esac
if [ "$pid" -le 1 ]; then
  printf 'PID 无效。\n' >&2; exit 1
fi
if ! kill -0 "$pid" 2>/dev/null; then
  rm -f "$pid_file"
  printf '后台服务已停止。\n'
  exit 0
fi
command_line=$(ps -p "$pid" -o args= 2>/dev/null || true)
case "$command_line" in
  *'sh start.sh '*|*'sh start.sh'|*'node scripts/launch.mjs'*) ;;
  *) printf 'PID %s 不属于预期启动进程，拒绝停止。\n' "$pid" >&2; exit 1 ;;
esac
# Older launchers record the shell PID rather than the Node PID.
case "$command_line" in
  *'node scripts/launch.mjs'*) target=$pid ;;
  *)
    target=$(ps -axo pid=,ppid=,args= | awk -v parent="$pid" '$2 == parent && $3 ~ /(^|\/)node$/ && $4 == "scripts/launch.mjs" {print $1; exit}')
    if [ -z "$target" ]; then
      printf '尚未找到 Node 启动进程，请稍后重试。\n' >&2
      exit 1
    fi ;;
esac
printf '正在停止后台服务，Node PID: %s\n' "$target"
kill -TERM "$target"
i=0
while [ "$i" -lt 30 ]; do
  state=$(ps -p "$target" -o stat= 2>/dev/null || true)
  case "$state" in
    ''|Z*) rm -f "$pid_file"; printf '后台服务已停止，日志及数据已保留。\n'; exit 0 ;;
  esac
  sleep 1
  i=$((i + 1))
done
printf '停止超时，保留 PID 文件，请检查进程和日志。\n' >&2
exit 1
