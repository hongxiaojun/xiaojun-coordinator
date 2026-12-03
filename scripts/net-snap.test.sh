#!/usr/bin/env bash
# 连通卡探测的命令与路径。不访问网络。
set -uo pipefail

root="$(cd "$(dirname "$0")/.." && pwd)"
fail=0

PYTHONDONTWRITEBYTECODE=1 python3 - "$root" <<'PY'
import importlib.machinery
import importlib.util
import pathlib
import sys

root = pathlib.Path(sys.argv[1])
loader = importlib.machinery.SourceFileLoader("net_snap", str(root / "scripts" / "net-snap.sh"))
spec = importlib.util.spec_from_loader(loader.name, loader)
mod = importlib.util.module_from_spec(spec)
loader.exec_module(mod)

errors = []

def check(name, ok):
    if ok:
        print(f"PASS {name}")
    else:
        print(f"FAIL {name}", file=sys.stderr)
        errors.append(name)

expect_dir = root / ".xiaojun" / "artifacts" / "net"
check("default dir follows repo", mod.DEFAULT_DIR == expect_dir)
check(
    "darwin ping waits in milliseconds",
    mod.ping_argv("darwin", "10.0.0.8") == ["ping", "-c", "1", "-W", "1000", "10.0.0.8"],
)
check(
    "linux ping waits one second",
    mod.ping_argv("linux", "10.0.0.8") == ["ping", "-c", "1", "-W", "1", "10.0.0.8"],
)
check(
    "bsd route",
    mod.parse_bsd_route("   gateway: 10.10.10.252\n  interface: en1\n")
    == ("10.10.10.252", "en1"),
)
check(
    "linux route",
    mod.parse_ip_route(
        "default via 10.10.10.252 dev wlp1s0 proto dhcp src 10.10.10.26 metric 600\n"
    )
    == ("10.10.10.252", "wlp1s0"),
)
check(
    "ifconfig skips loopback",
    mod.parse_ifconfig(
        "en1: flags=8863<UP>\n\tinet 10.10.10.19 netmask 0xffffff00\n"
        "lo0: flags=8049<UP>\n\tinet 127.0.0.1 netmask 0xff000000\n"
    )
    == [{"name": "en1", "inet": "10.10.10.19"}],
)
check(
    "ip addr skips loopback",
    mod.parse_ip_addr(
        "1: lo    inet 127.0.0.1/8 scope host lo\n"
        "2: wlp1s0    inet 10.10.10.26/24 brd 10.10.10.255 scope global wlp1s0\n"
    )
    == [{"name": "wlp1s0", "inet": "10.10.10.26"}],
)
sys.exit(1 if errors else 0)
PY
code=$?
if [[ "$code" -ne 0 ]]; then
  fail=1
fi

needle="/Users/xiao""jun"
if rg -n --glob '!.git/**' --fixed-strings "$needle" "$root" >/dev/null; then
  echo "FAIL mac home path remains" >&2
  rg -n --glob '!.git/**' --fixed-strings "$needle" "$root" >&2
  fail=1
else
  echo "PASS no mac home path"
fi

exit "$fail"
