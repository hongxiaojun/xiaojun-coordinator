#!/usr/bin/env bash
# TDD 测试集（Phase 2）：跨角色互学 XLEARN + AIMD 通信进化 + 夜间蒸馏 + 盲评包 + 一键回滚 + launchd plist
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XJ="$ROOT/scripts/xj"
RUNNER="$ROOT/scripts/xj-evolve-daily.sh"
PLIST="$ROOT/launchd/com.xiaojun.coordinator-evolve.plist"
FAIL=0
PASS=0

TMPDIR_TEST="$(mktemp -d "${TMPDIR:-/tmp}/xj-p2-test.XXXXXX")"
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

# 构造隔离临时测试仓库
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

cat > "$GLOBAL_MEM/user/USER_MODEL.yaml" <<'EOF'
version: 1
decision_weights:
  structural_fix_over_bandaid: 0.92
communication_rules:
  - "先给<=100字人类简报"
EOF

# 1. XLEARN 跨角色互学总线：上游归因 + 上下文自动注入 + ACK 吸收
assert_exit "xlearn add upstream_attr _tom -> _pm" 0 "$XJ" --repo "$REPO" xlearn add \
  --task TASK-20261214-001 --kind upstream_attr --from _tom --to _pm \
  --summary "契约未写明 L5 断网失败边界导致下游返工" \
  --action "所有网络类契约必须写清断网/超时/重连行为" \
  --evidence "REVIEW-001"
XLR_ID="$(python3 -c 'import json,sys; print(json.loads(open(sys.argv[1]).read())["xlearn_id"])' "$TMPDIR_TEST/out" 2>/dev/null || echo "")"
if [ -n "$XLR_ID" ]; then
  ok "xlearn returned id ($XLR_ID)"
else
  bad "xlearn id" "empty xlearn_id"
fi

assert_exit "xlearn list for _pm" 0 "$XJ" --repo "$REPO" xlearn list --to _pm
assert_grep "xlearn list shows upstream lesson" 'L5 断网失败边界' "$TMPDIR_TEST/out"

assert_exit "ctx compile injects pending xlearn into _pm packet" 0 "$XJ" --repo "$REPO" ctx compile \
  --task TASK-20261214-002 --role product_manager --goal "设计路由器自动重连契约" --mode C --json
assert_grep "ctx packet contains xlearn_items" 'L5 断网失败边界' "$TMPDIR_TEST/out"

assert_exit "xlearn ack marks item absorbed" 0 "$XJ" --repo "$REPO" xlearn ack --id "${XLR_ID:-XLR-00000000-001}"
assert_exit "xlearn list pending for _pm now empty" 0 "$XJ" --repo "$REPO" xlearn list --to _pm --pending
assert_grep "pending list is empty []" '^\[\]$' "$TMPDIR_TEST/out"

# 2. AIMD 通信机制自进化：连续 10 次干净交接 -> delta_handoff；1 次 FIX_REQUEST -> strict_full_anchor
for i in 1 2 3 4 5 6 7 8 9 10; do
  "$XJ" --repo "$REPO" msg send --task "TASK-20261214-00${i}" --from _lead --to _dev --type HANDOFF \
    --payload-json '{"state":"SELF_CHECKED"}' >/dev/null 2>&1 || true
done
assert_exit "comms report computes AIMD delta_handoff after 10 clean handoffs" 0 "$XJ" --repo "$REPO" comms report --json
assert_grep "edge _lead->_dev compressed to delta_handoff" 'delta_handoff' "$TMPDIR_TEST/out"

# 注入 1 次返工退回 -> 立刻乘性收紧
"$XJ" --repo "$REPO" msg send --task TASK-20261214-011 --from _lead --to _dev --type FIX_REQUEST \
  --payload-json '{"reason":"漏了接口字段"}' >/dev/null 2>&1 || true
assert_exit "comms report tightens edge after rework" 0 "$XJ" --repo "$REPO" comms report --json
assert_grep "edge _lead->_dev tightened to strict_full_anchor" 'strict_full_anchor' "$TMPDIR_TEST/out"

assert_exit "ctx compile reflects comms_density for _dev" 0 "$XJ" --repo "$REPO" ctx compile \
  --task TASK-20261214-012 --role implementer --goal "修复接口字段" --mode S --json
assert_grep "ctx packet exposes comms_density" '"comms_density"' "$TMPDIR_TEST/out"

# 3. Probation 过期自动淘汰 + 重复踩坑告警 + 一键回滚
# 构造一条已过期试用规则和一条重复坑点
python3 - "$GLOBAL_MEM/LESSONS.jsonl" <<'PY'
import json, sys
p = sys.argv[1]
rows = [
  {
    "lesson_id": "LES-20261101-001", "owner_agent": "_pm", "role": "product_manager",
    "track": "heuristic", "status": "probation", "created_at": "2026-11-01T00:00:00+08:00",
    "task_ids": [], "scope": "old", "title": "长期未命中的过期试用规则",
    "rule": "长期未命中的过期试用规则", "evidence": [{"type": "log", "ref": "old"}],
    "compile_target": "playbook", "helped": 0, "neutral": 0, "hurt": 0,
    "probation_until": "2026-11-15", "rollback": "deprecate", "tags": ["old"], "history": []
  },
  {
    "lesson_id": "LES-20261120-001", "owner_agent": "_dev", "role": "implementer",
    "track": "deterministic", "status": "active", "created_at": "2026-11-20T00:00:00+08:00",
    "task_ids": [], "scope": "macos-bash", "title": "bash 3.2 全角变量坑",
    "rule": "bash 3.2 全角变量用 ${var}", "evidence": [{"type": "log", "ref": "e1"}],
    "compile_target": "playbook", "helped": 0, "neutral": 0, "hurt": 0,
    "probation_until": None, "rollback": "deprecate", "tags": ["bash", "macos"], "history": []
  },
  {
    "lesson_id": "LES-20261214-001", "owner_agent": "_dev", "role": "implementer",
    "track": "deterministic", "status": "active", "created_at": "2026-12-14T00:00:00+08:00",
    "task_ids": [], "scope": "macos-bash", "title": "再次触发 bash 3.2 全角变量坑",
    "rule": "bash 3.2 全角字符前变量用 ${var}", "evidence": [{"type": "log", "ref": "e2"}],
    "compile_target": "playbook", "helped": 0, "neutral": 0, "hurt": 0,
    "probation_until": None, "rollback": "deprecate", "tags": ["bash", "macos"], "history": []
  }
]
with open(p, "w", encoding="utf-8") as fh:
    for r in rows:
        fh.write(json.dumps(r, ensure_ascii=False) + "\n")
PY

assert_exit "evolve daily runs sweep, repeat-mistake detection & emits artifacts" 0 \
  "$XJ" --repo "$REPO" evolve daily --date 2026-12-14
assert_grep "expired probation auto-deprecated" '"lesson_id": "LES-20261101-001".*"status": "deprecated"' "$GLOBAL_MEM/LESSONS.jsonl"
assert_grep "daily digest generated" 'EVOLVE-20261214' "$REPO/.xiaojun/artifacts/evolution/EVOLVE-20261214.md"
assert_grep "daily digest flags repeat mistake alert" 'REPEAT_MISTAKE_ALERT' "$REPO/.xiaojun/artifacts/evolution/EVOLVE-20261214.md"
assert_grep "blind judge packet generated for CodeBuddy/Codex" 'CodeBuddy|Codex' "$REPO/.xiaojun/artifacts/evolution/JUDGE-INPUT-20261214.md"
assert_grep "blind judge packet enforces anti-sycophancy rubric" '建设性反对' "$REPO/.xiaojun/artifacts/evolution/JUDGE-INPUT-20261214.md"

# 4. Option A 一键回滚
assert_exit "evolve rollback demotes active lesson with reason" 0 \
  "$XJ" --repo "$REPO" evolve rollback --id LES-20261214-001 --reason "用户一键回滚测试" --global
assert_grep "rolled back lesson marked deprecated" '"lesson_id": "LES-20261214-001".*"status": "deprecated"' "$GLOBAL_MEM/LESSONS.jsonl"

# 5. 夜间调度脚本 scripts/xj-evolve-daily.sh + launchd plist 语法验证
if [ -x "$RUNNER" ]; then
  ok "xj-evolve-daily.sh executable exists"
  assert_exit "xj-evolve-daily.sh --repo --no-judge runs cleanly" 0 \
    env XJ_GLOBAL_MEMORY="$GLOBAL_MEM" "$RUNNER" --repo "$REPO" --date 2026-12-14 --no-judge
else
  bad "xj-evolve-daily.sh exists" "missing or not executable: $RUNNER"
fi

if [ -f "$PLIST" ]; then
  assert_exit "launchd evolve plist valid XML (plutil -lint)" 0 plutil -lint "$PLIST"
else
  bad "launchd plist exists" "missing: $PLIST"
fi

echo "=== Phase 2 Summary: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
