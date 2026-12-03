#!/usr/bin/env bash
set -euo pipefail

HOST="${1:-hong}"
FAILS=0
PASS=0

ok()   { echo "PASS: $1"; PASS=$((PASS+1)); }
fail() { echo "FAIL: $1"; FAILS=$((FAILS+1)); }

check() {
  local desc="$1"; shift
  if ssh -o BatchMode=yes -o ConnectTimeout=8 "$HOST" "$@" >/dev/null 2>&1; then
    ok "$desc"
  else
    fail "$desc"
  fi
}

# 1. coordinator repo
check "AGENTS.md exists"          'test -f ~/xiaojun-coordinator/AGENTS.md'
check "SKILL.md exists"           'test -f ~/xiaojun-coordinator/SKILL.md'
check "install.sh exists"         'test -f ~/xiaojun-coordinator/install.sh'
check "agents/ exists"            'test -d ~/xiaojun-coordinator/agents'

# 2. git history preserved (bundle worked)
check "git repo exists"           'test -d ~/xiaojun-coordinator/.git'
check "git remote origin set"     'git -C ~/xiaojun-coordinator remote get-url origin >/dev/null'
check "git log at least 1 commit" 'test "$(git -C ~/xiaojun-coordinator rev-list --count HEAD)" -ge 1'

# 3. skills symlink (install.sh)
check "claude skills link"        'test -L ~/.claude/skills/xiaojun-coordinator'
check "grok   skills link"        'test -L ~/.grok/skills/xiaojun-coordinator'
check "codex  skills link"        'test -L ~/.codex/skills/xiaojun-coordinator'

# 4. agent entry files (rsync'd)
AGENTS=(_xiaojun _mirror _watch _pm _lead _dev _tom _hw _ship)
for a in "${AGENTS[@]}"; do
  check "agent $a in ~/.claude/agents" "test -f ~/.claude/agents/$a.md"
done
# two personal agents (①A ②A)
for a in _樊登 _kobe; do
  check "agent $a in ~/.claude/agents" "test -f ~/.claude/agents/$a.md"
done

echo
echo "=== Summary: PASS=$PASS FAIL=$FAILS ==="
[ "$FAILS" -eq 0 ]
