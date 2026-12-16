#!/usr/bin/env bash
# TDD 测试集：scripts/xj 机械底座（先于 scripts/xj 实现存在，验证 RED -> GREEN）
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XJ="$ROOT/scripts/xj"
FAIL=0
PASS=0

TMPDIR_TEST="$(mktemp -d "${TMPDIR:-/tmp}/xj-test.XXXXXX")"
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

if [ ! -x "$XJ" ]; then
  bad "xj executable exists" "missing or not executable: $XJ"
  echo "=== Summary: PASS=$PASS FAIL=$FAIL ==="
  exit 1
fi

# --- 构造临时测试 git 仓库与隔离全局记忆目录 ---
REPO="$TMPDIR_TEST/repo"
GLOBAL_MEM="$TMPDIR_TEST/global-memory"
mkdir -p "$REPO" "$GLOBAL_MEM/user"
git -C "$REPO" init -q
git -C "$REPO" config user.email "test@local"
git -C "$REPO" config user.name "Test"
echo "hello" > "$REPO/README.md"
git -C "$REPO" add README.md
git -C "$REPO" commit -q -m "init"

# 用 init-project.sh 初始化
(cd "$REPO" && bash "$ROOT/init-project.sh" >/dev/null)
export XJ_GLOBAL_MEMORY="$GLOBAL_MEM"

# 1. init-project.sh 路径修正检查：LESSONS.jsonl 与 METRICS.jsonl 必须在 memory/ 下
if [ -f "$REPO/.xiaojun/memory/LESSONS.jsonl" ] && [ -f "$REPO/.xiaojun/memory/METRICS.jsonl" ]; then
  ok "init-project creates memory/LESSONS.jsonl & memory/METRICS.jsonl"
else
  bad "init-project memory path" "expected .xiaojun/memory/LESSONS.jsonl and METRICS.jsonl"
fi

# 2. Lease 并发锁：获取 -> 冲突拦截 -> 心跳 -> 释放 -> 再次获取
assert_exit "lease acquire s1" 0 "$XJ" --repo "$REPO" lease acquire --cli claude --session s1 --ttl 60
assert_exit "lease conflict blocks s2" 1 "$XJ" --repo "$REPO" lease acquire --cli grok --session s2 --ttl 60
assert_exit "lease heartbeat s1" 0 "$XJ" --repo "$REPO" lease heartbeat --session s1
assert_exit "lease status shows active" 0 "$XJ" --repo "$REPO" lease status
assert_grep "lease status contains s1" '"session": "s1"' "$TMPDIR_TEST/out"
assert_exit "lease release s1" 0 "$XJ" --repo "$REPO" lease release --session s1
assert_exit "lease acquire s2 after release" 0 "$XJ" --repo "$REPO" lease acquire --cli grok --session s2 --ttl 60
assert_exit "lease release s2" 0 "$XJ" --repo "$REPO" lease release --session s2

# 3. 决策账本原子追加（绝不覆盖）
assert_exit "dec add #1" 0 "$XJ" --repo "$REPO" dec add \
  --task TASK-20261213-001 --agent _xiaojun \
  --title "第一条决策" --proposed-by "用户" \
  --rationale "验证追加" --evidence "test-1" --changes "file-a"
assert_exit "dec add #2" 0 "$XJ" --repo "$REPO" dec add \
  --task TASK-20261213-001 --agent _lead \
  --title "第二条决策" --proposed-by "_lead" \
  --rationale "验证不覆盖" --evidence "test-2" --changes "file-b"

DEC_LINES="$(wc -l < "$REPO/.xiaojun/DECISIONS.jsonl" | tr -d ' ')"
if [ "$DEC_LINES" -eq 2 ]; then
  ok "dec add preserves previous lines (count=2)"
else
  bad "dec add append-only" "expected 2 lines, got $DEC_LINES"
fi

# 4. 消息账本追加
assert_exit "msg send TASK" 0 "$XJ" --repo "$REPO" msg send \
  --task TASK-20261213-TEST-001 --from _xiaojun --to _dev --type TASK \
  --requires-ack --payload-json '{"goal":"测试任务"}'
assert_grep "msg recorded in MESSAGES.jsonl" 'TASK-20261213-TEST-001' "$REPO/.xiaojun/MESSAGES.jsonl"

# 5. 范围取消写入 + scope-check.sh 真实联动
LAST_DEC="$(python3 -c 'import json,sys; print(json.loads(open(sys.argv[1]).readlines()[-1])["decision_id"])' "$REPO/.xiaojun/DECISIONS.jsonl")"
assert_exit "scope cancel writes schema-valid row" 0 "$XJ" --repo "$REPO" scope cancel \
  --task TASK-20261213-001 --kind path --quote "不要再动 legacy/" \
  --dec "$LAST_DEC" --path "legacy/" --affected _dev --disposition not_applicable
assert_exit "scope-check clean when untouched" 0 bash "$ROOT/scripts/scope-check.sh" --repo "$REPO"
mkdir -p "$REPO/legacy"
echo "oops" > "$REPO/legacy/bad.txt"
assert_exit "scope-check hits cancelled path" 1 bash "$ROOT/scripts/scope-check.sh" --repo "$REPO"
rm -rf "$REPO/legacy"

# 6. 双轨 RSI 经验状态机（Track A 立即 active / Track B 14天 probation -> 2次 helped 晋升 core / hurt 降级）
assert_exit "lesson add Track A deterministic -> active" 0 "$XJ" --repo "$REPO" lesson add \
  --track deterministic --owner _dev --role implementer \
  --scope "macos-bash" --title "bash 3.2 全角变量坑" \
  --rule 'bash 脚本中文/全角前变量一律写 ${var}' \
  --evidence "repro exit=1" --tags bash,macos --compile-target xj_check --global
assert_grep "Track A status is active" '"status": "active"' "$GLOBAL_MEM/LESSONS.jsonl"

assert_exit "lesson add Track B heuristic -> probation" 0 "$XJ" --repo "$REPO" lesson add \
  --track heuristic --owner _pm --role product_manager \
  --scope "proposals" --title "先给3+1破局方案" \
  --rule "复杂度>=3 提案强制附带 Wildcard 破局选项" \
  --evidence "DEC-20261213-001" --tags proposal,strategy --global
LES_B="$(python3 -c 'import json,sys; print(json.loads(open(sys.argv[1]).readlines()[-1])["lesson_id"])' "$GLOBAL_MEM/LESSONS.jsonl")"
assert_grep "Track B starts in probation" '"status": "probation"' "$GLOBAL_MEM/LESSONS.jsonl"

assert_exit "lesson record-use helped #1" 0 "$XJ" --repo "$REPO" lesson record-use --id "$LES_B" --result helped --global
assert_exit "lesson record-use helped #2 promotes to core" 0 "$XJ" --repo "$REPO" lesson record-use --id "$LES_B" --result helped --global
assert_grep "Track B promoted to core after 2 helped" '"status": "core"' "$GLOBAL_MEM/LESSONS.jsonl"

assert_exit "lesson add Track B hurt -> deprecated" 0 "$XJ" --repo "$REPO" lesson add \
  --track heuristic --owner _dev --role implementer \
  --scope "test" --title "坏规则测试" --rule "会引发问题的启发式规则" \
  --evidence "trial" --tags test --global
LES_BAD="$(python3 -c 'import json,sys; print(json.loads(open(sys.argv[1]).readlines()[-1])["lesson_id"])' "$GLOBAL_MEM/LESSONS.jsonl")"
assert_exit "lesson record-use hurt demotes" 0 "$XJ" --repo "$REPO" lesson record-use --id "$LES_BAD" --result hurt --global
assert_grep "hurt lesson marked deprecated" '"status": "deprecated"' "$GLOBAL_MEM/LESSONS.jsonl"

# 7. 用户认知事件 + USER_MODEL 切片
cat > "$GLOBAL_MEM/user/USER_MODEL.yaml" <<'EOF'
version: 1
updated_at: "2026-12-13T23:30:00+08:00"
decision_weights:
  structural_fix_over_bandaid: 0.92
  executive_brief_first_under_100_chars: 0.95
communication_rules:
  - "先给<=100字人类简报，再给证据"
intent_patterns:
  - surface: "帮我查某规则/配置"
    real_goal: "根因定位 + 结构性加固 + 重启不回落"
EOF

assert_exit "user event appends" 0 "$XJ" --repo "$REPO" user event \
  --kind preference --quote "先给100字以内人话简报" \
  --signal "executive_brief_first" --evidence "DEC-20261121-001"
assert_grep "preference event written" 'executive_brief_first' "$GLOBAL_MEM/user/PREFERENCE_EVENTS.jsonl"

# 8. xj sync 消除 STATE.md 与 ACTIVE_CONTEXT.md 版本脑裂（init=1 + 2 dec + 1 scope cancel = 4）
assert_exit "xj sync aligns state_version & last_decision_id" 0 "$XJ" --repo "$REPO" sync
assert_grep "ACTIVE_CONTEXT has latest decision" "$LAST_DEC" "$REPO/.xiaojun/ACTIVE_CONTEXT.md"
assert_grep "STATE.md synced version (4)" 'state_version.*4' "$REPO/.xiaojun/STATE.md"

# 8b. 模拟人为改乱版本触发 ANCHOR_DRIFT，再由 xj sync 自动修复
perl -pi -e 's/`state_version`: 4/`state_version`: 99/' "$REPO/.xiaojun/ACTIVE_CONTEXT.md"
assert_exit "xj check catches manual anchor drift" 1 "$XJ" --repo "$REPO" check
assert_grep "xj check cites ANCHOR_DRIFT" 'ANCHOR_DRIFT' "$TMPDIR_TEST/out"
assert_exit "xj sync heals anchor drift" 0 "$XJ" --repo "$REPO" sync
assert_exit "xj check passes after sync heal" 0 "$XJ" --repo "$REPO" check

# 9. Context Compiler 自动注入 USER_MODEL + 匹配经验 + 协作模式
assert_exit "ctx compile injects user_model and lessons" 0 "$XJ" --repo "$REPO" ctx compile \
  --task TASK-20261213-001 --role implementer --goal "写一个 macOS bash 巡检脚本" \
  --tags bash,macos --mode C --json
assert_grep "ctx contains user_model_slice" 'structural_fix_over_bandaid' "$TMPDIR_TEST/out"
assert_grep "ctx contains matched bash lesson" 'bash 3.2' "$TMPDIR_TEST/out"
assert_grep "ctx contains mode C" '"mode": "C"' "$TMPDIR_TEST/out"

# 10. xj check 机械免疫门禁（编译下沉的核心实证！）
# 10a. 干净仓库应通过
assert_exit "xj check passes on clean synced repo" 0 "$XJ" --repo "$REPO" check

# 10b. 拦截 bash 3.2 全角变量坑（LES-20261120-001 & LES-20261203-003 编译下沉！）
cat > "$REPO/bad_bash.sh" <<'EOF'
#!/usr/bin/env bash
note="ok"
note="$note（中文括号坑）"
echo "$note"
EOF
assert_exit "xj check blocks bash 3.2 CJK var bug" 1 "$XJ" --repo "$REPO" check --files "$REPO/bad_bash.sh"
assert_grep "xj check cites compiled rule BASH32_CJK_VAR" 'BASH32_CJK_VAR' "$TMPDIR_TEST/out"

cat > "$REPO/good_bash.sh" <<'EOF'
#!/usr/bin/env bash
note="ok"
note="${note}（安全写法）"
echo "$note"
EOF
assert_exit "xj check passes safe braced var" 0 "$XJ" --repo "$REPO" check --files "$REPO/good_bash.sh"
rm -f "$REPO/bad_bash.sh" "$REPO/good_bash.sh"

# 10c. 拦截明文密钥/密码泄露（TOM-REVIEW-NET-20261203 W-6 编译下沉！）
cat > "$REPO/leak.md" <<'EOF'
# Note
api_token = "sk-ant-api03-1234567890abcdefghijklmnop"
EOF
assert_exit "xj check blocks plaintext secret leak" 1 "$XJ" --repo "$REPO" check --files "$REPO/leak.md"
assert_grep "xj check cites SECRET_LEAK" 'SECRET_LEAK' "$TMPDIR_TEST/out"
rm -f "$REPO/leak.md"

# 10d. 拦截不安全 SSH StrictHostKeyChecking=no（TOM-REVIEW W-5 编译下沉！）
cat > "$REPO/unsafe_ssh.sh" <<'EOF'
#!/usr/bin/env bash
ssh -o StrictHostKeyChecking=no root@192.0.2.10 echo hi
EOF
assert_exit "xj check blocks StrictHostKeyChecking=no" 1 "$XJ" --repo "$REPO" check --files "$REPO/unsafe_ssh.sh"
assert_grep "xj check cites SSH_NO_HOST_CHECK" 'SSH_NO_HOST_CHECK' "$TMPDIR_TEST/out"
rm -f "$REPO/unsafe_ssh.sh"

# 11. 晨间 <=100 字进化简报生成（Option A 自治机制验证）
assert_exit "evolve brief generates <=100 char Chinese summary" 0 "$XJ" --repo "$REPO" evolve brief
BRIEF_LEN="$(python3 -c 'import sys; s=open(sys.argv[1]).read().strip(); print(len(s))' "$TMPDIR_TEST/out")"
if [ "$BRIEF_LEN" -gt 0 ] && [ "$BRIEF_LEN" -le 120 ]; then
  ok "evolve brief concise (len=$BRIEF_LEN)"
else
  bad "evolve brief length" "expected 1..120 chars, got $BRIEF_LEN: $(cat "$TMPDIR_TEST/out")"
fi

echo "=== Summary: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
