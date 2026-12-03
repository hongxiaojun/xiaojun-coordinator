#!/usr/bin/env bash
# 备份日志路径。不提交、不推送。
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
backup="$root/backup.sh"
fail=0

if ! grep -q -- '--print-log-file' "$backup"; then
  echo "FAIL --print-log-file not implemented" >&2
  exit 1
fi

check() {
  local name="$1" expect="$2"
  shift 2
  local got
  got="$("$@" 2>"$root/scripts/.backup-test.err")" || true
  if [[ "$got" == "$expect" ]]; then
    printf 'PASS %s\n' "$name"
  else
    printf 'FAIL %s expected %s got %s\n' "$name" "$expect" "$got" >&2
    fail=1
  fi
}

check "darwin log" "/h/Library/Logs/xiaojun-backup.log" \
  env HOME=/h "$backup" --print-log-file Darwin
check "linux log" "/h/.local/state/xiaojun/xiaojun-backup.log" \
  env HOME=/h XDG_STATE_HOME= "$backup" --print-log-file Linux
check "xdg log" "/var/state/xiaojun/xiaojun-backup.log" \
  env HOME=/h XDG_STATE_HOME=/var/state "$backup" --print-log-file Linux

rm -f "$root/scripts/.backup-test.err"
exit "$fail"
