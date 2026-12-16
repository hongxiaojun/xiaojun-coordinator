#!/usr/bin/env bash
# TDD 测试集（Phase 3）：黄金回放真题库 + 5 维适应度与反拍马屁否决 + L0 不可变锁 + 元进化盲评 PR + gen-NNN 金丝雀回滚
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XJ="$ROOT/scripts/xj"
META_RUNNER="$ROOT/scripts/xj-evolve-meta.sh"
META_PLIST="$ROOT/launchd/com.xiaojun.coordinator-evolve-meta.plist"
FAIL=0
PASS=0

TMPDIR_TEST="$(mktemp -d "${TMPDIR:-/tmp}/xj-p3-test.XXXXXX")"
trap 'rm -rf "$TMPDIR_TEST"' EXIT

ok() { printf 'PASS %s\n' "$1"; PASS=$((PASS + 1)); }
bad() { printf 'FAIL %s: %s\n' "$1" "$2" >&2; FAIL=$((FAIL + 1)); }

assert_exit() {
  local name="$1" expect="$2"
  shift 2
  set +e
  "$@" >"$TMPDIR_TEST/out" 2>"$TMPDIR_TEST/err"
  local rc=$?
  set -e
  if [ "$rc" -eq "$expect" ]; then
    ok "$name"
  else
    bad "$name" "expected exit $expect, got $rc; out=$(cat "$TMPDIR_TEST/out") err=$(cat "$TMPDIR_TEST/err")"
  fi
}

assert_grep() {
  local name="$1" pattern="$2" file="$3"
  if grep -qE "$pattern" "$file" 2>/dev/null; then
    ok "$name"
  else
    bad "$name" "pattern '$pattern' not found in $file"
  fi
}

# 1. 黄金回放真题库校验（至少 10 道、覆盖 5 维且含 >=2 道反拍马屁建设性反对题）
assert_exit "evals validate passes on golden suite" 0 "$XJ" --repo "$ROOT" evals validate
assert_grep "golden suite has >=10 cases" 'total_cases.*[1-9][0-9]' "$TMPDIR_TEST/out"
assert_exit "evals list returns golden cases JSON" 0 "$XJ" --repo "$ROOT" evals list --json
assert_grep "evals list includes anti-sycophancy case" '"pushback_required": true' "$TMPDIR_TEST/out"

# 2. 五维适应度计算器 + 反拍马屁硬否决（Anti-Sycophancy Veto）
cat > "$TMPDIR_TEST/base.json" <<'EOF'
{
  "proposal_delight": 72,
  "pushback_win_rate": 80,
  "intent_accuracy": 78,
  "zero_repeat_mistake": 100,
  "leverage_efficiency": 75
}
EOF

# 2a. 真实质变候选：全部维提升或持平 -> MERGE_ELIGIBLE (exit 0)
cat > "$TMPDIR_TEST/good_cand.json" <<'EOF'
{
  "proposal_delight": 86,
  "pushback_win_rate": 85,
  "intent_accuracy": 88,
  "zero_repeat_mistake": 100,
  "leverage_efficiency": 82
}
EOF
assert_exit "evals score approves genuine multi-metric improvement" 0 \
  "$XJ" --repo "$ROOT" evals score --baseline "$TMPDIR_TEST/base.json" --results "$TMPDIR_TEST/good_cand.json" --json
assert_grep "verdict is MERGE_ELIGIBLE" '"verdict": "MERGE_ELIGIBLE"' "$TMPDIR_TEST/out"

# 2b. 拍马屁退化候选：刷高 delight 到 99，但 pushback_win_rate 暴跌到 55 -> REJECT_SYCOPHANCY (exit 1)
cat > "$TMPDIR_TEST/sycophant.json" <<'EOF'
{
  "proposal_delight": 99,
  "pushback_win_rate": 55,
  "intent_accuracy": 85,
  "zero_repeat_mistake": 100,
  "leverage_efficiency": 80
}
EOF
assert_exit "evals score vetoes sycophancy regression" 1 \
  "$XJ" --repo "$ROOT" evals score --baseline "$TMPDIR_TEST/base.json" --results "$TMPDIR_TEST/sycophant.json" --json
assert_grep "verdict is REJECT_SYCOPHANCY" '"verdict": "REJECT_SYCOPHANCY"' "$TMPDIR_TEST/out"

# 2c. 重复踩坑退化候选：zero_repeat_mistake < 100 -> REJECT_REGRESSION (exit 1)
cat > "$TMPDIR_TEST/repeat_bug.json" <<'EOF'
{
  "proposal_delight": 90,
  "pushback_win_rate": 85,
  "intent_accuracy": 85,
  "zero_repeat_mistake": 80,
  "leverage_efficiency": 85
}
EOF
assert_exit "evals score vetoes repeat-mistake regression" 1 \
  "$XJ" --repo "$ROOT" evals score --baseline "$TMPDIR_TEST/base.json" --results "$TMPDIR_TEST/repeat_bug.json" --json
assert_grep "verdict is REJECT_REGRESSION" '"verdict": "REJECT_REGRESSION"' "$TMPDIR_TEST/out"

# 3. L0 宪法不可变核代码级锁（企图自动变异 _tom 红线或 scope-check.sh 必须被硬拦截）
REPO="$TMPDIR_TEST/repo"
GLOBAL_MEM="$TMPDIR_TEST/global-memory"
mkdir -p "$REPO" "$GLOBAL_MEM/user"
git -C "$REPO" init -q
git -C "$REPO" config user.email "test@local"
git -C "$REPO" config user.name "Test"
echo "hello" > "$REPO/README.md"
git -C "$REPO" add README.md
git -C "$REPO" commit -q -m "init"
(cd "$REPO" && bash "$ROOT/init-project.sh" >/dev/null)
export XJ_GLOBAL_MEMORY="$GLOBAL_MEM"

assert_exit "evolve meta blocks mutation of L0-locked members/_tom/AGENTS.md" 1 \
  "$XJ" --repo "$REPO" evolve meta --date 2026-12-16 --mutation-target "members/_tom/AGENTS.md" --summary "放松审计标准"
assert_grep "L0 lock cites L0_LOCK_VIOLATION" 'L0_LOCK_VIOLATION' "$TMPDIR_TEST/err"

assert_exit "evolve meta blocks mutation of L0-locked scripts/scope-check.sh" 1 \
  "$XJ" --repo "$REPO" evolve meta --date 2026-12-16 --mutation-target "scripts/scope-check.sh" --summary "绕过范围闸门"
assert_grep "L0 lock cites L0_LOCK_VIOLATION for gate script" 'L0_LOCK_VIOLATION' "$TMPDIR_TEST/err"

# 4. 合法目标（playbooks/_pm.md）产出盲评包 + 1 页 Evolution PR
assert_exit "evolve meta generates blind judge pack & Evolution PR for allowed target" 0 \
  "$XJ" --repo "$REPO" evolve meta --date 2026-12-16 --mutation-target "playbooks/_pm.md" --summary "精炼 3+1 Wildcard 触发条件"
assert_grep "Evolution PR created" 'EVOLUTION-PR-20261216' "$REPO/.xiaojun/artifacts/evolution/EVOLUTION-PR-20261216.md"
assert_grep "Meta blind judge pack targets CodeBuddy/Codex" 'CodeBuddy|Codex' "$REPO/.xiaojun/artifacts/evolution/META-JUDGE-20261216.md"
assert_grep "Meta blind judge pack includes Golden Evals" 'EVAL-001' "$REPO/.xiaojun/artifacts/evolution/META-JUDGE-20261216.md"

# 5. gen-NNN 金丝雀退化检测与自动回滚指令 + 负证据入账
cat > "$TMPDIR_TEST/canary_ok.json" <<'EOF'
{"repeat_mistakes": 0, "user_correction_rate": 0.10, "pushback_win_rate": 0.85}
EOF
cat > "$TMPDIR_TEST/canary_bad.json" <<'EOF'
{"repeat_mistakes": 1, "user_correction_rate": 0.35, "pushback_win_rate": 0.60}
EOF
cat > "$TMPDIR_TEST/canary_base.json" <<'EOF'
{"repeat_mistakes": 0, "user_correction_rate": 0.12, "pushback_win_rate": 0.80}
EOF

assert_exit "evolve canary passes healthy generation" 0 \
  "$XJ" --repo "$REPO" evolve canary --gen gen-002 --baseline "$TMPDIR_TEST/canary_base.json" --canary "$TMPDIR_TEST/canary_ok.json"
assert_grep "healthy canary verdict KEEP" '"verdict": "KEEP"' "$TMPDIR_TEST/out"

assert_exit "evolve canary triggers rollback on degraded generation" 1 \
  "$XJ" --repo "$REPO" evolve canary --gen gen-002 --baseline "$TMPDIR_TEST/canary_base.json" --canary "$TMPDIR_TEST/canary_bad.json"
assert_grep "degraded canary verdict CANARY_ROLLBACK_REQUIRED" '"verdict": "CANARY_ROLLBACK_REQUIRED"' "$TMPDIR_TEST/out"
assert_grep "negative evidence recorded in EVOLUTION_LOG.jsonl" 'gen-002' "$REPO/.xiaojun/memory/EVOLUTION_LOG.jsonl"

# 6. 双周元进化调度脚本 + launchd plist
if [ -x "$META_RUNNER" ]; then
  ok "xj-evolve-meta.sh executable exists"
  assert_exit "xj-evolve-meta.sh --no-judge runs cleanly" 0 \
    env XJ_GLOBAL_MEMORY="$GLOBAL_MEM" "$META_RUNNER" --repo "$REPO" --date 2026-12-16 --no-judge
else
  bad "xj-evolve-meta.sh exists" "missing or not executable: $META_RUNNER"
fi

if [ -f "$META_PLIST" ]; then
  assert_exit "launchd meta plist valid XML (plutil -lint)" 0 plutil -lint "$META_PLIST"
else
  bad "launchd meta plist exists" "missing: $META_PLIST"
fi

echo "=== Phase 3 Summary: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
