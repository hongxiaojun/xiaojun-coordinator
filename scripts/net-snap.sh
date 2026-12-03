#!/usr/bin/env python3
"""从本机打一张家庭网络连通卡。只探测命令行点名的地址，不扫网段。"""

import argparse
import json
import re
import socket
import subprocess
import sys
import time
from datetime import datetime
from pathlib import Path

ADDR = re.compile(r"^(\d{1,3}(?:\.\d{1,3}){3})(?::(\d{1,5}))?$")
ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DIR = ROOT / ".xiaojun" / "artifacts" / "net"


def computer_name():
    try:
        out = subprocess.check_output(
            ["scutil", "--get", "ComputerName"], text=True, stderr=subprocess.DEVNULL
        ).strip()
        if out:
            return out
    except (OSError, subprocess.CalledProcessError):
        pass
    return subprocess.check_output(["hostname"], text=True).strip()


def parse_target(raw):
    match = ADDR.fullmatch(raw.strip())
    if not match:
        raise ValueError(raw)
    address = match.group(1)
    octets = [int(part) for part in address.split(".")]
    if any(part > 255 for part in octets):
        raise ValueError(raw)
    port = int(match.group(2)) if match.group(2) else None
    if port is not None and not 1 <= port <= 65535:
        raise ValueError(raw)
    return address, port


def parse_ifconfig(text):
    found = []
    name = ""
    for line in text.splitlines():
        if line and not line[0].isspace():
            name = line.split(":", 1)[0]
            continue
        parts = line.split()
        if len(parts) >= 2 and parts[0] == "inet" and not parts[1].startswith("127."):
            found.append({"name": name, "inet": parts[1]})
    return found


def parse_ip_addr(text):
    found = []
    for line in text.splitlines():
        parts = line.split()
        if "inet" not in parts:
            continue
        index = parts.index("inet")
        if index < 1 or index + 1 >= len(parts):
            continue
        address = parts[index + 1].split("/", 1)[0]
        if address.startswith("127."):
            continue
        found.append({"name": parts[index - 1], "inet": address})
    return found


def interfaces():
    try:
        out = subprocess.check_output(["ifconfig"], text=True, stderr=subprocess.DEVNULL)
        return parse_ifconfig(out)
    except (OSError, subprocess.CalledProcessError):
        out = subprocess.check_output(
            ["ip", "-4", "-o", "addr", "show"], text=True, stderr=subprocess.DEVNULL
        )
        return parse_ip_addr(out)


def parse_bsd_route(text):
    gateway = ""
    iface = ""
    for line in text.splitlines():
        stripped = line.strip()
        if stripped.startswith("gateway:"):
            gateway = stripped.split()[1]
        elif stripped.startswith("interface:"):
            iface = stripped.split()[1]
    return gateway, iface


def parse_ip_route(text):
    for line in text.splitlines():
        parts = line.split()
        if not parts or parts[0] != "default":
            continue
        gateway = parts[parts.index("via") + 1] if "via" in parts else ""
        iface = parts[parts.index("dev") + 1] if "dev" in parts else ""
        return gateway, iface
    return "", ""


def default_route():
    if sys.platform == "darwin":
        out = subprocess.check_output(
            ["route", "-n", "get", "default"], text=True, stderr=subprocess.DEVNULL
        )
        return parse_bsd_route(out)
    out = subprocess.check_output(
        ["ip", "route", "show", "default"], text=True, stderr=subprocess.DEVNULL
    )
    return parse_ip_route(out)


def ping_argv(platform, address):
    wait = "1000" if platform == "darwin" else "1"
    return ["ping", "-c", "1", "-W", wait, address]


def ping(address):
    result = subprocess.run(
        ping_argv(sys.platform, address),
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    return "up" if result.returncode == 0 else "down"


def tcp_open(address, port):
    sock = socket.socket()
    sock.settimeout(2)
    try:
        return "open" if sock.connect_ex((address, port)) == 0 else "closed"
    except OSError:
        return "closed"
    finally:
        sock.close()


def load_latest(directory):
    pointer = directory / "LATEST"
    if not pointer.is_file():
        return None
    path = directory / pointer.read_text(encoding="utf-8").strip()
    if not path.is_file():
        return None
    try:
        card = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError:
        return None
    card["_path"] = str(path)
    return card


def covers(card, wanted, now, max_age, host):
    if card.get("kind") != "net-card" or card.get("host") != host:
        return False
    epoch = card.get("observed_epoch")
    if not isinstance(epoch, int) or now - epoch > max_age or epoch > now + 60:
        return False
    by_addr = {
        item.get("address"): item
        for item in card.get("targets", [])
        if isinstance(item, dict)
    }
    for address, port in wanted:
        item = by_addr.get(address)
        if item is None:
            return False
        if port is None:
            continue
        ports = item.get("ports")
        if not isinstance(ports, list):
            return False
        if not any(
            isinstance(entry, dict) and entry.get("port") == port for entry in ports
        ):
            return False
    return True


def probe(wanted):
    grouped = {}
    for address, port in wanted:
        grouped.setdefault(address, set())
        if port is not None:
            grouped[address].add(port)
    targets = []
    for address, ports in grouped.items():
        targets.append(
            {
                "address": address,
                "ping": ping(address),
                "ports": [
                    {"port": port, "tcp": tcp_open(address, port)}
                    for port in sorted(ports)
                ],
            }
        )
    return targets


def main():
    parser = argparse.ArgumentParser(description="打一张本机连通卡")
    parser.add_argument("--target", action="append", default=[])
    parser.add_argument("--out", type=Path, default=DEFAULT_DIR)
    parser.add_argument("--ttl", type=int, default=900)
    parser.add_argument("--refresh", action="store_true")
    args = parser.parse_args()
    if not args.target:
        print("没有 --target", file=__import__("sys").stderr)
        raise SystemExit(2)
    try:
        wanted = [parse_target(item) for item in args.target]
    except ValueError as exc:
        print(f"目标不是单个 IPv4 或 IPv4:端口：{exc}", file=__import__("sys").stderr)
        raise SystemExit(2)

    host = computer_name()
    now = int(time.time())
    args.out.mkdir(parents=True, exist_ok=True)
    if not args.refresh:
        latest = load_latest(args.out)
        if latest and covers(latest, wanted, now, args.ttl, host):
            print(latest["_path"])
            return

    gateway, iface = default_route()
    card = {
        "kind": "net-card",
        "observed_epoch": now,
        "observed_at": datetime.now().astimezone().isoformat(timespec="seconds"),
        "host": host,
        "ttl_seconds": args.ttl,
        "interfaces": interfaces(),
        "default_gateway": gateway,
        "default_interface": iface,
        "targets": probe(wanted),
    }
    stamp = datetime.now().astimezone().strftime("%Y%m%d-%H%M%S")
    path = args.out / f"SNAP-{stamp}.json"
    path.write_text(json.dumps(card, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    (args.out / "LATEST").write_text(path.name + "\n", encoding="utf-8")
    print(path)


if __name__ == "__main__":
    main()
