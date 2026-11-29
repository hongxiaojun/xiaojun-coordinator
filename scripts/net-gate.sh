#!/usr/bin/env python3
"""连通卡闸门。退出码 0 通过，1 阻断，2 用法或卡损坏。"""

import argparse
import json
import re
import subprocess
import sys

ADDR = re.compile(r"^(\d{1,3}(?:\.\d{1,3}){3})(?::(\d{1,5}))?$")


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
    octets = [int(part) for part in match.group(1).split(".")]
    if any(part > 255 for part in octets):
        raise ValueError(raw)
    port = int(match.group(2)) if match.group(2) else None
    if port is not None and not 1 <= port <= 65535:
        raise ValueError(raw)
    return match.group(1), port


def fail(code, message):
    print(message, file=sys.stderr)
    raise SystemExit(code)


def main():
    parser = argparse.ArgumentParser(description="检查连通卡是否覆盖本次目标")
    parser.add_argument("--card", required=True)
    parser.add_argument("--target", action="append", default=[])
    parser.add_argument("--now", type=int)
    parser.add_argument("--max-age", type=int, default=900)
    parser.add_argument("--expect-host")
    args = parser.parse_args()

    if not args.target:
        fail(2, "没有 --target")

    try:
        targets = [parse_target(item) for item in args.target]
    except ValueError as exc:
        fail(2, f"目标不是单个 IPv4 或 IPv4:端口：{exc}")

    try:
        with open(args.card, encoding="utf-8") as handle:
            card = json.load(handle)
    except FileNotFoundError:
        fail(1, "没有连通卡")
    except (OSError, json.JSONDecodeError):
        fail(2, "连通卡读不出来")

    if not isinstance(card, dict) or card.get("kind") != "net-card":
        fail(2, "连通卡格式不对")
    host = card.get("host")
    epoch = card.get("observed_epoch")
    listed = card.get("targets")
    if not isinstance(host, str) or not host.strip():
        fail(2, "连通卡格式不对")
    if not isinstance(epoch, int) or not isinstance(listed, list):
        fail(2, "连通卡格式不对")

    now = args.now if args.now is not None else int(__import__("time").time())
    if epoch > now + 60:
        fail(2, "连通卡时间在未来")
    if now - epoch > args.max_age:
        fail(1, "连通卡已过期")

    expect = args.expect_host if args.expect_host is not None else computer_name()
    if host != expect:
        fail(1, "连通卡不是这台机器打的")

    by_addr = {}
    for item in listed:
        if isinstance(item, dict) and isinstance(item.get("address"), str):
            by_addr[item["address"]] = item

    for address, port in targets:
        item = by_addr.get(address)
        if item is None:
            fail(1, f"目标不在连通卡上：{address}")
        if port is None:
            if item.get("ping") != "up":
                fail(1, f"目标不通：{address}")
            continue
        ports = item.get("ports")
        if not isinstance(ports, list):
            fail(1, f"端口不在连通卡上：{address}:{port}")
        open_ports = {
            entry.get("port")
            for entry in ports
            if isinstance(entry, dict) and entry.get("tcp") == "open"
        }
        if port not in open_ports:
            fail(1, f"端口不通：{address}:{port}")

    print("连通卡通过")


if __name__ == "__main__":
    main()
