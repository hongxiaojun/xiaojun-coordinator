#!/usr/bin/env bash
# TDD 端到端测试集（Option 2 + Tier A 自治维护迭代工厂）：
# 覆盖 P0 抢占、No-Repro 拒单、拒收学习+指纹去重、30s 红测上诉、二审+返工上限、Bug-to-Immunity、
# 脏分支隔离 worktree 自动发版推送（patch 自动 / minor 拦停 RC）、QUIET_GREEN 收敛、AUTO_PAUSE 熔断与跨仓看板。
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
XJ="$ROOT/scripts/xj"
RUNNER="$ROOT/scripts/xj-auto-iter.sh"
PLIST="$ROOT/launchd/com.xiaojun.coordinator-auto-iter.plist"
FAIL=0
PASS=0

TMPDIR_TEST="$(mktemp -d "${TMPDIR:-/tmp}/xj-auto-test.XXXXXX")"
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

# 构造带 bare origin 远端 + 多版本文件（Cargo.toml / tauri.conf.json）+ 脏 feature 分支的模拟仓库
ORIGIN="$TMPDIR_TEST/origin.git"
REPO="$TMPDIR_TEST/app"
GLOBAL_MEM="$TMPDIR_TEST/global-memory"
mkdir -p "$ORIGIN" "$REPO/src-tauri" "$GLOBAL_MEM/user"
git init --bare -q "$ORIGIN"
git -C "$REPO" init -q -b main
git -C "$REPO" config user.email "test@local"
git -C "$REPO" config user.name "Test"
git -C "$REPO" remote add origin "$ORIGIN"

cat > "$REPO/src-tauri/Cargo.toml" <<'EOF'
[package]
name = "demo-app"
version = "0.1.0"
EOF
cat > "$REPO/src-tauri/tauri.conf.json" <<'EOF'
{
  "productName": "Demo",
  "version": "0.1.0"
}
EOF
echo "ok" > "$REPO/README.md"
git -C "$REPO" add .
git -C "$REPO" commit -q -m "init v0.1.0"
git -C "$REPO" tag -a v0.1.0 -m "v0.1.0"
git -C "$REPO" push -q origin main --tags

# 切到脏功能分支（模拟用户本地未提交的功能分支现场）
git -C "$REPO" checkout -q -b feature-wip
echo "uncommitted wip" >> "$REPO/README.md"

(cd "$REPO" && bash "$ROOT/init-project.sh" >/dev/null)
export XJ_GLOBAL_MEMORY="$GLOBAL_MEM"
echo "$REPO" > "$GLOBAL_MEM/REPOS.txt"

# 1. auto init
assert_exit "auto init creates config and ledgers" 0 "$XJ" --repo "$REPO" auto init \
  --base-branch main --tier A \
  --version-file src-tauri/Cargo.toml --version-file src-tauri/tauri.conf.json \
  --test-cmd "true" --max-patch-lines 300

# 2. No-Repro No-Bug 门禁 + P3_NIT 截流
assert_exit "propose P1_BUG without repro or evidence blocked" 1 "$XJ" --repo "$REPO" auto propose \
  --proposer codebuddy --priority P1_BUG --owner _dev --title "疑似内存泄漏" --fingerprint "fp-no-repro"
assert_grep "cites NO_REPRO_NO_BUG" 'NO_REPRO_NO_BUG' "$TMPDIR_TEST/err"

assert_exit "propose P3_NIT deferred and never auto-released" 0 "$XJ" --repo "$REPO" auto propose \
  --proposer codebuddy --priority P3_NIT --owner _dev --title "变量命名微调" --evidence "style" --fingerprint "fp-nit-1"
assert_grep "P3_NIT marked DEFERRED_NIT" '"status": "DEFERRED_NIT"' "$TMPDIR_TEST/out"

# 3. 合法 P1_BUG 提单 + P0_USER 绝对抢占优先级
assert_exit "propose valid P1_BUG" 0 "$XJ" --repo "$REPO" auto propose \
  --proposer codex --priority P1_BUG --owner _dev --title "空指针崩溃" \
  --evidence "test crash" --repro-cmd "false" --fingerprint "fp-null-crash" --bump patch
FND1="$(python3 -c 'import json,sys; print(json.loads(open(sys.argv[1]).read())["item_id"])' "$TMPDIR_TEST/out" 2>/dev/null || echo "")"

assert_exit "inbox P0_USER jumps ahead of P1_BUG" 0 "$XJ" --repo "$REPO" auto inbox \
  --p0 --title "用户急修：PDF 导出乱码" --detail "优先级最高，立刻修复" --owner _dev --bump patch
USR1="$(python3 -c 'import json,sys; print(json.loads(open(sys.argv[1]).read())["item_id"])' "$TMPDIR_TEST/out" 2>/dev/null || echo "")"

assert_exit "auto next returns P0_USER before P1_BUG" 0 "$XJ" --repo "$REPO" auto next --json
assert_grep "next item is P0_USER ($USR1)" "\"item_id\": \"${USR1}\"" "$TMPDIR_TEST/out"

# 4. 拒收 + 理由留痕 + XLEARN 提出者学习 + 指纹拦截重复报错
assert_exit "propose false positive P2_OPT" 0 "$XJ" --repo "$REPO" auto propose \
  --proposer codebuddy --priority P2_OPT --owner _lead --title "拆分单文件工具" \
  --evidence "file has 120 lines" --fingerprint "fp-fake-split" --bump patch
FND_FP="$(python3 -c 'import json,sys; print(json.loads(open(sys.argv[1]).read())["item_id"])' "$TMPDIR_TEST/out" 2>/dev/null || echo "")"

assert_exit "triage REJECT records reason and feeds proposer XLEARN" 0 "$XJ" --repo "$REPO" auto triage \
  --id "${FND_FP:-FND-0}" --owner _lead --verdict REJECT \
  --reason-code BY_DESIGN --reason "奥卡姆剃刀：120行单文件无需拆层" --evidence "AGENTS.md"
assert_grep "dispute logged" 'fp-fake-split' "$REPO/.xiaojun/AUTO_DISPUTES.jsonl"
assert_grep "proposer XLEARN emitted" '"to": "codebuddy"' "$REPO/.xiaojun/memory/XLEARN.jsonl"

assert_exit "duplicate rejected fingerprint blocked mechanically" 1 "$XJ" --repo "$REPO" auto propose \
  --proposer codebuddy --priority P2_OPT --owner _lead --title "再次建议拆分单文件工具" \
  --evidence "120 lines" --fingerprint "fp-fake-split" --bump patch
assert_grep "cites DUPLICATE_REJECTED_FINGERPRINT" 'DUPLICATE_REJECTED_FINGERPRINT' "$TMPDIR_TEST/err"

# 5. Option 2 双向校准：Owner 偷懒拒收真实 Bug -> 提出者用 30s RED 失败测试上诉推翻！
assert_exit "lazy owner wrongly rejects real bug FND1" 0 "$XJ" --repo "$REPO" auto triage \
  --id "${FND1:-FND-0}" --owner _dev --verdict REJECT \
  --reason-code FALSE_POSITIVE --reason "我这边没复现" --evidence "guess"

assert_exit "appeal with passing command (no repro) denied" 1 "$XJ" --repo "$REPO" auto appeal \
  --id "${FND1:-FND-0}" --by codex --repro-cmd "true"

assert_exit "appeal with failing RED command overturns REJECT -> ACCEPTED" 0 "$XJ" --repo "$REPO" auto appeal \
  --id "${FND1:-FND-0}" --by codex --repro-cmd "false"
assert_grep "overturned to ACCEPTED" '"status": "ACCEPTED"' "$TMPDIR_TEST/out"
assert_grep "lazy evaluator calibrated via XLEARN" '"to": "_dev"' "$REPO/.xiaojun/memory/XLEARN.jsonl"

# 6. 二审 + 返工 2 次熔断升级 + Option 2 Bug-to-Immunity 自动编译入全局经验
assert_exit "triage ACCEPT P0_USER" 0 "$XJ" --repo "$REPO" auto triage \
  --id "${USR1:-USR-0}" --owner _dev --verdict ACCEPT --reason "用户 P0 立刻修复"
assert_exit "review2 FAIL #1 increments rework" 0 "$XJ" --repo "$REPO" auto review2 \
  --id "${USR1:-USR-0}" --reviewer _tom --verdict FAIL --evidence "缺回归测试"
assert_exit "review2 PASS + Bug-to-Immunity global lesson" 0 "$XJ" --repo "$REPO" auto review2 \
  --id "${USR1:-USR-0}" --reviewer _tom --verdict PASS --evidence "全量单测绿" --diff-lines 42 \
  --immunity-candidate "PDF导出必须校验UTF-8字体映射防乱码"
assert_grep "global immunity lesson registered" 'UTF-8字体映射' "$GLOBAL_MEM/LESSONS.jsonl"

# 连续 2 次 FAIL 触发 ESCALATED_TO_USER（防返工死循环）
assert_exit "review2 FAIL #1 on FND1" 0 "$XJ" --repo "$REPO" auto review2 \
  --id "${FND1:-FND-0}" --reviewer _tom --verdict FAIL --evidence "仍崩"
assert_exit "review2 FAIL #2 escalates FND1 to user" 0 "$XJ" --repo "$REPO" auto review2 \
  --id "${FND1:-FND-0}" --reviewer _tom --verdict FAIL --evidence "二轮仍崩"
assert_grep "FND1 escalated after 2 rework loops" '"status": "ESCALATED_TO_USER"' "$TMPDIR_TEST/out"

# 7. Tier A 分级发布熔断（真实 L4：不破坏脏 feature-wip，patch 自动升双版本文件+CHANGELOG+tag+推 bare origin！）
assert_exit "Tier A patch auto-releases cleanly via isolated worktree and pushes origin" 0 \
  "$XJ" --repo "$REPO" auto release-plan --id "${USR1:-USR-0}" --apply --push --json
assert_grep "release decision AUTO_RELEASE_PATCH" '"decision": "AUTO_RELEASE_PATCH"' "$TMPDIR_TEST/out"
assert_grep "bumped to v0.1.1" '"next_version": "0.1.1"' "$TMPDIR_TEST/out"

# 验证 bare origin 已收到 main 与 v0.1.1，且 Cargo.toml & tauri.conf.json & CHANGELOG.md 均已更新，而脏 feature-wip 毫发无损！
if git -C "$ORIGIN" rev-parse --verify refs/tags/v0.1.1 >/dev/null 2>&1; then
  ok "origin received tag v0.1.1"
else
  bad "origin tag v0.1.1" "tag v0.1.1 missing in bare origin"
fi
if git -C "$ORIGIN" show v0.1.1:src-tauri/Cargo.toml | grep -q 'version = "0.1.1"' && \
   git -C "$ORIGIN" show v0.1.1:src-tauri/tauri.conf.json | grep -q '"version": "0.1.1"' && \
   git -C "$ORIGIN" show v0.1.1:CHANGELOG.md | grep -q 'v0.1.1'; then
  ok "origin v0.1.1 bumped Cargo.toml, tauri.conf.json & CHANGELOG.md"
else
  bad "origin release contents" "version files or CHANGELOG not bumped in v0.1.1"
fi
CUR_BR="$(git -C "$REPO" branch --show-current)"
if [ "$CUR_BR" = "feature-wip" ] && grep -q 'uncommitted wip' "$REPO/README.md"; then
  ok "user dirty feature-wip branch completely untouched"
else
  bad "dirty branch safety" "branch=$CUR_BR or wip lost"
fi

# 7b. Tier A 对 minor 改动自动拦停在 READY_FOR_RELEASE_RC（不自动推送）
assert_exit "propose minor optimization" 0 "$XJ" --repo "$REPO" auto propose \
  --proposer codebuddy --priority P2_OPT --owner _lead --title "新增全文增量索引" \
  --evidence "bench 5x faster" --fingerprint "fp-minor-index" --bump minor
FND_MIN="$(python3 -c 'import json,sys; print(json.loads(open(sys.argv[1]).read())["item_id"])' "$TMPDIR_TEST/out" 2>/dev/null || echo "")"
"$XJ" --repo "$REPO" auto triage --id "${FND_MIN:-FND-0}" --owner _lead --verdict ACCEPT --reason "收益高" >/dev/null
"$XJ" --repo "$REPO" auto review2 --id "${FND_MIN:-FND-0}" --reviewer _tom --verdict PASS --evidence "全测绿" --diff-lines 180 >/dev/null
assert_exit "Tier A holds minor release at READY_FOR_RELEASE_RC" 0 \
  "$XJ" --repo "$REPO" auto release-plan --id "${FND_MIN:-FND-0}" --json
assert_grep "minor decision is READY_FOR_RELEASE_RC" '"decision": "READY_FOR_RELEASE_RC"' "$TMPDIR_TEST/out"

# 8. QUIET_GREEN 收敛态 + P0 自动唤醒 + AUTO_PAUSE 熔断 + 跨仓看板
# 关闭剩余项测试收敛（先把 FND_MIN 标 RELEASED 模拟清零）
python3 - "$REPO/.xiaojun/AUTO_BACKLOG.jsonl" <<'PY'
import json, sys
p = sys.argv[1]
rows = [json.loads(l) for l in open(p, encoding="utf-8") if l.strip()]
for r in rows:
    if r["status"] not in ("RELEASED", "REJECTED", "DEFERRED_NIT"):
        r["status"] = "RELEASED"
open(p, "w", encoding="utf-8").write("".join(json.dumps(r, ensure_ascii=False) + "\n" for r in rows))
PY
assert_exit "clean audit #1 stays ACTIVE" 0 "$XJ" --repo "$REPO" auto record-clean-audit
assert_exit "clean audit #2 converges to QUIET_GREEN" 0 "$XJ" --repo "$REPO" auto record-clean-audit
assert_grep "state converged to QUIET_GREEN" '"state": "QUIET_GREEN"' "$TMPDIR_TEST/out"

assert_exit "new P0_USER immediately wakes QUIET_GREEN -> ACTIVE" 0 "$XJ" --repo "$REPO" auto inbox \
  --p0 --title "唤醒测试" --detail "新 P0" --owner _dev --bump patch
assert_exit "auto status --all shows repo summary" 0 "$XJ" --repo "$REPO" auto status --all --json
assert_grep "status --all shows ACTIVE and latest_tag v0.1.1" '"state": "ACTIVE"' "$TMPDIR_TEST/out"
assert_grep "status --all reports v0.1.1" '"latest_tag": "v0.1.1"' "$TMPDIR_TEST/out"

assert_exit "auto pause sets circuit breaker" 0 "$XJ" --repo "$REPO" auto pause --reason "人工急停测试"
assert_exit "auto next blocked while PAUSED" 1 "$XJ" --repo "$REPO" auto next --json
assert_exit "auto resume clears circuit breaker" 0 "$XJ" --repo "$REPO" auto resume

# 9. 调度脚本与 launchd plist 验证
if [ -x "$RUNNER" ]; then
  ok "xj-auto-iter.sh executable exists"
  TEST_LOG="$TMPDIR_TEST/auto-iter.log"
  assert_exit "xj-auto-iter.sh --dry-run --no-llm runs cleanly" 0 \
    env XJ_GLOBAL_MEMORY="$GLOBAL_MEM" XJ_AUTO_LOG_FILE="$TEST_LOG" "$RUNNER" --repo "$REPO" --dry-run --no-llm
  if [ ! -f "$TEST_LOG" ]; then
    ok "dry-run does not pollute auto-iter log file"
  else
    bad "dry-run log isolation" "dry-run wrote to $TEST_LOG"
  fi
  # 回归测试：mock codebuddy 验证 prompt 经 stdin 传入不被 --add-dir 吞掉，且无账本变更时绝不误报 audited_by_codebuddy
  MOCK_BIN="$TMPDIR_TEST/mock-bin"
  mkdir -p "$MOCK_BIN"
  cat > "$MOCK_BIN/codebuddy" <<'EOF'
#!/usr/bin/env bash
STDIN_TXT="$(cat)"
printf 'ARGS=%s\nSTDIN=%s\n' "$*" "$STDIN_TXT" > "${MOCK_OUT}"
exit 0
EOF
  chmod +x "$MOCK_BIN/codebuddy"
  # 腾空未完成 P0，触发 Finder 审查分支
  python3 - "$REPO/.xiaojun/AUTO_BACKLOG.jsonl" <<'PY'
import json, sys
p = sys.argv[1]
rows = [json.loads(l) for l in open(p, encoding="utf-8") if l.strip()]
for r in rows:
    r["status"] = "RELEASED"
open(p, "w", encoding="utf-8").write("".join(json.dumps(r, ensure_ascii=False) + "\n" for r in rows))
PY
  assert_exit "runner detects no_state_change when finder exits 0 without ledger write" 0 \
    env XJ_GLOBAL_MEMORY="$GLOBAL_MEM" XJ_AUTO_LOG_FILE="$TEST_LOG" MOCK_OUT="$TMPDIR_TEST/mock-cb.txt" \
    "$RUNNER" --repo "$REPO" --finder "$MOCK_BIN/codebuddy"
  assert_grep "reports finder_codebuddy_no_state_change" "finder_codebuddy_no_state_change" "$TMPDIR_TEST/out"
  assert_grep "prompt delivered via stdin (not swallowed by --add-dir)" "auto propose --proposer codebuddy" "$TMPDIR_TEST/mock-cb.txt"
else
  bad "xj-auto-iter.sh exists" "missing or not executable: $RUNNER"
fi

if [ -f "$PLIST" ]; then
  assert_exit "launchd auto-iter plist valid XML (plutil -lint)" 0 plutil -lint "$PLIST"
else
  bad "launchd auto-iter plist exists" "missing: $PLIST"
fi

echo "=== Auto-Iter Summary: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
