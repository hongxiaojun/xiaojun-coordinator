#!/usr/bin/env bash
# 连通卡闸门的失败测试。先于 net-gate.sh 的通过行为存在。
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
gate="$root/scripts/net-gate.sh"
now=1700000000
fail=0

tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/net-gate-test.XXXXXX")"
trap 'rm -rf "$tmpdir"' EXIT

write_card() {
  local epoch="$1" host="$2" ping="$3" tcp="$4"
  cat > "$tmpdir/card.json" <<EOF
{
  "kind": "net-card",
  "observed_epoch": $epoch,
  "observed_at": "2026-11-28T23:07:31+08:00",
  "host": "$host",
  "ttl_seconds": 900,
  "interfaces": [{"name": "en1", "inet": "192.0.2.19"}],
  "default_gateway": "192.0.2.252",
  "default_interface": "en1",
  "targets": [
    {
      "address": "192.0.2.8",
      "ping": "$ping",
      "ports": [{"port": 8000, "tcp": "$tcp"}]
    }
  ]
}
EOF
}

check() {
  local name="$1" expect="$2"
  shift 2
  set +e
  "$gate" "$@" >"$tmpdir/out" 2>"$tmpdir/err"
  local code=$?
  set -e
  if [[ "$code" -eq "$expect" ]]; then
    printf 'PASS %s\n' "$name"
  else
    printf 'FAIL %s expected %s got %s\n' "$name" "$expect" "$code" >&2
    cat "$tmpdir/err" >&2
    fail=1
  fi
}

if [[ ! -x "$gate" ]]; then
  echo "FAIL gate script missing: $gate" >&2
  exit 1
fi

check "missing card" 1 --card "$tmpdir/nope.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.8
check "no target" 2 --card "$tmpdir/nope.json" --now "$now" --expect-host "workstation-a"

write_card "$now" "workstation-a" up open
check "fresh target up" 0 --card "$tmpdir/card.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.8
check "fresh port open" 0 --card "$tmpdir/card.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.8:8000

write_card $((now - 901)) "workstation-a" up open
check "stale" 1 --card "$tmpdir/card.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.8

write_card "$now" "workstation-b" up open
check "wrong host" 1 --card "$tmpdir/card.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.8

write_card "$now" "workstation-a" up open
check "target absent" 1 --card "$tmpdir/card.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.31

write_card "$now" "workstation-a" down open
check "ping down" 1 --card "$tmpdir/card.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.8
check "port open ignores ping" 0 --card "$tmpdir/card.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.8:8000

write_card "$now" "workstation-a" up closed
check "port closed" 1 --card "$tmpdir/card.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.8:8000

printf '{}\n' > "$tmpdir/card.json"
check "malformed" 2 --card "$tmpdir/card.json" --now "$now" --expect-host "workstation-a" --target 192.0.2.8

exit "$fail"
