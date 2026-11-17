#!/usr/bin/env bash
# scope-check.sh — 范围取消的机械闸
#
# 把「本次改动」与 .xiaojun/SCOPE.jsonl 里已冻结（cancelled / deferred）的范围求交。
# 交集非空 → 退出码 1，说明有人还在动已取消的范围。
# 规则见 protocols/scope.md §6。
#
# 用法：
#   scope-check.sh [--repo DIR] [--base REF] [--no-untracked] [--json] [--quiet]
#
# 退出码：0 = clean / no_ledger，1 = hit，2 = 用法或数据错误（fail closed）

set -uo pipefail

prog="$(basename "$0")"
repo="."
base="HEAD"
base_given=0
untracked=1
mode="text"
quiet=0

usage() {
  cat <<'EOF'
scope-check.sh — 把本次改动与已取消范围求交

用法：
  scope-check.sh [选项]

选项：
  --repo DIR       仓库目录，默认当前目录
  --base REF       比较基准，默认 HEAD（只算工作区未提交改动）
                   要覆盖已提交的改动，传取消前的 commit 或 origin/main
  --no-untracked   不计未跟踪文件（默认计入）
  --json           输出机器可读 JSON
  --quiet          只给退出码，不打印
  -h, --help       本帮助

退出码：
  0  clean / no_ledger
  1  hit（有交集，视为闸门不通过）
  2  用法或数据错误（缺 git、SCOPE.jsonl 行不合法、ref 不存在）

匹配规则（paths 一律相对仓库根）：
  src/foo/     目录前缀，匹配 src/foo 下所有文件
  src/*.py     通配，* 不跨目录，** 跨目录，? 单字符
  src/foo.py   精确文件，同时匹配同名目录下的文件
EOF
}

while [ $# -gt 0 ]; do
  case "$1" in
    --repo)        [ $# -ge 2 ] || { echo "$prog: --repo 需要参数" >&2; exit 2; }
                   repo="$2"; shift 2 ;;
    --base)        [ $# -ge 2 ] || { echo "$prog: --base 需要参数" >&2; exit 2; }
                   base="$2"; base_given=1; shift 2 ;;
    --no-untracked) untracked=0; shift ;;
    --json)        mode="json"; shift ;;
    --quiet)       quiet=1; shift ;;
    -h|--help)     usage; exit 0 ;;
    *)             echo "$prog: 未知参数 $1（--help 看用法）" >&2; exit 2 ;;
  esac
done

command -v git >/dev/null 2>&1 || { echo "$prog: 找不到 git" >&2; exit 2; }
command -v python3 >/dev/null 2>&1 || { echo "$prog: 找不到 python3" >&2; exit 2; }

root="$(git -C "$repo" rev-parse --show-toplevel 2>/dev/null)" || {
  echo "$prog: $repo 不是一个 git 仓库" >&2
  exit 2
}

ledger="$root/.xiaojun/SCOPE.jsonl"
tmpdir="$(mktemp -d "${TMPDIR:-/tmp}/scope-check.XXXXXX")" || exit 2
trap 'rm -rf "$tmpdir"' EXIT
files="$tmpdir/files"

if git -C "$root" rev-parse --verify --quiet "${base}^{commit}" >/dev/null 2>&1; then
  git -C "$root" diff --name-only -z --no-renames "$base" -- > "$files" || exit 2
  base_desc="$base"
else
  if [ "$base_given" -eq 1 ]; then
    echo "$prog: --base $base 不是有效 ref" >&2
    exit 2
  fi
  # 空仓库（还没有 commit）：所有已跟踪文件都算改动
  git -C "$root" ls-files -z > "$files" || exit 2
  base_desc="(no commits)"
fi

if [ "$untracked" -eq 1 ]; then
  git -C "$root" ls-files -z --others --exclude-standard >> "$files" || exit 2
fi

python3 - "$ledger" "$files" "$mode" "$base_desc" "$quiet" "$root" <<'PY'
import json
import os
import re
import sys

ledger, files_path, mode, base_desc, quiet, root = sys.argv[1:7]
quiet = quiet == "1"

def die(msg):
    sys.stderr.write("scope-check.sh: %s\n" % msg)
    sys.exit(2)

def emit(text_line, payload):
    if quiet:
        return
    if mode == "json":
        sys.stdout.write(json.dumps(payload, ensure_ascii=False, sort_keys=False) + "\n")
    else:
        sys.stdout.write(text_line if text_line.endswith("\n") else text_line + "\n")

# 改动文件：NUL 分隔，去重保序
raw = open(files_path, "rb").read()
changed = []
seen = set()
for chunk in raw.split(b"\0"):
    if not chunk:
        continue
    path = chunk.decode("utf-8", "surrogateescape").strip("\n")
    if not path or path in seen:
        continue
    seen.add(path)
    changed.append(path)

def rel(p):
    return os.path.relpath(p, root) if os.path.isabs(p) else p

ledger_rel = rel(ledger)

if not os.path.exists(ledger):
    emit(
        "scope_check: no_ledger\nledger: %s（文件不存在，视为从未取消过任何范围）" % ledger_rel,
        {"scope_check": "no_ledger", "ledger": ledger_rel, "base": base_desc, "hits": []},
    )
    sys.exit(0)

rows = []
with open(ledger, encoding="utf-8") as fh:
    for lineno, line in enumerate(fh, 1):
        line = line.strip()
        if not line:
            continue
        try:
            row = json.loads(line)
        except ValueError as exc:
            die("%s:%d 不是合法 JSON（%s）" % (ledger_rel, lineno, exc))
        if not isinstance(row, dict):
            die("%s:%d 不是 JSON 对象" % (ledger_rel, lineno))
        for key in ("scope_id", "status", "paths", "disposition"):
            if key not in row:
                die("%s:%d 缺字段 %s" % (ledger_rel, lineno, key))
        if not isinstance(row["paths"], list) or not all(
            isinstance(p, str) for p in row["paths"]
        ):
            die("%s:%d paths 不是字符串数组" % (ledger_rel, lineno))
        rows.append((lineno, row))

voided = {r["supersedes"] for _, r in rows if isinstance(r.get("supersedes"), str)}
frozen = [
    (ln, r)
    for ln, r in rows
    if r.get("status") in ("cancelled", "deferred") and r["scope_id"] not in voided
]

def normalize(pattern):
    p = pattern.replace("\\", "/").strip()
    while p.startswith("./"):
        p = p[2:]
    p = p.lstrip("/")
    while "//" in p:
        p = p.replace("//", "/")
    return p

def glob_regex(pattern):
    out = []
    i = 0
    n = len(pattern)
    while i < n:
        c = pattern[i]
        if c == "*":
            if pattern[i:i + 2] == "**":
                i += 2
                if i < n and pattern[i] == "/":
                    out.append("(?:.*/)?")
                    i += 1
                else:
                    out.append(".*")
                continue
            out.append("[^/]*")
            i += 1
        elif c == "?":
            out.append("[^/]")
            i += 1
        elif c == "[":
            j = i + 1
            if j < n and pattern[j] in "!^":
                j += 1
            if j < n and pattern[j] == "]":
                j += 1
            while j < n and pattern[j] != "]":
                j += 1
            if j >= n:
                out.append(r"\[")
                i += 1
            else:
                cls = pattern[i + 1:j]
                if cls.startswith("!"):
                    cls = "^" + cls[1:]
                out.append("[" + cls.replace("\\", "\\\\") + "]")
                i = j + 1
        else:
            out.append(re.escape(c))
            i += 1
    return re.compile("^" + "".join(out) + "$")

def matcher(pattern):
    p = normalize(pattern)
    if p in ("", "."):
        return lambda path: True
    if p.endswith("/"):
        prefix = p
        return lambda path: path.startswith(prefix)
    if any(ch in p for ch in "*?["):
        rx = glob_regex(p)
        return lambda path: bool(rx.match(path))
    prefix = p + "/"
    return lambda path: path == p or path.startswith(prefix)

hits = []
scopes = []
for _, row in frozen:
    scopes.append(row["scope_id"])
    for pattern in row["paths"]:
        test = matcher(pattern)
        for path in changed:
            if test(path):
                hits.append(
                    {
                        "scope_id": row["scope_id"],
                        "status": row["status"],
                        "pattern": pattern,
                        "file": path,
                        "disposition": row.get("disposition"),
                    }
                )

if hits:
    lines = ["scope_check: hit", "base: %s" % base_desc,
             "scopes: %d frozen, %d hits" % (len(scopes), len(hits))]
    for h in hits:
        lines.append(
            "%s  %s  %s  <- %s"
            % (h["scope_id"], h["status"], h["pattern"], h["file"])
        )
    emit(
        "\n".join(lines),
        {
            "scope_check": "hit",
            "ledger": ledger_rel,
            "base": base_desc,
            "checked_files": len(changed),
            "frozen_scopes": scopes,
            "hits": hits,
        },
    )
    sys.exit(1)

emit(
    "scope_check: clean\nbase: %s\nscopes: %d frozen, %d changed files"
    % (base_desc, len(scopes), len(changed)),
    {
        "scope_check": "clean",
        "ledger": ledger_rel,
        "base": base_desc,
        "checked_files": len(changed),
        "frozen_scopes": scopes,
        "hits": [],
    },
)
sys.exit(0)
PY

rc=$?
exit "$rc"
