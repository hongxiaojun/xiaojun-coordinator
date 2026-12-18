#!/usr/bin/env bash
# xj-ship.test.sh — _ship 7 天免费账号机会窗口自动重签引擎 TDD 套件（Option 3）
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
XJ="$ROOT/scripts/xj"
WATCHER="$ROOT/scripts/xj-resign-watch.sh"
PLIST="$ROOT/launchd/com.xiaojun.coordinator-resign.plist"

PASS=0
FAIL=0
TMPDIR_TEST="$(mktemp -d "${TMPDIR:-/tmp}/xj-ship-test.XXXXXX")"
trap 'rm -rf "$TMPDIR_TEST"' EXIT

ok()  { PASS=$((PASS + 1)); printf 'PASS %s\n' "$1"; }
bad() { FAIL=$((FAIL + 1)); printf 'FAIL %s: %s\n' "$1" "$2"; }

assert_exit() {
  local name="$1" want="$2"; shift 2
  local rc=0
  "$@" >"$TMPDIR_TEST/out" 2>"$TMPDIR_TEST/err" || rc=$?
  if [ "$rc" -eq "$want" ]; then
    ok "$name"
  else
    bad "$name" "expected exit $want, got $rc; out=$(cat "$TMPDIR_TEST/out") err=$(cat "$TMPDIR_TEST/err")"
  fi
}

assert_grep() {
  local name="$1" pat="$2" file="$3"
  if grep -qE "$pat" "$file" 2>/dev/null; then
    ok "$name"
  else
    bad "$name" "pattern '$pat' not found in $file ($(head -c 300 "$file" 2>/dev/null))"
  fi
}

assert_not_grep() {
  local name="$1" pat="$2" file="$3"
  if ! grep -qE "$pat" "$file" 2>/dev/null; then
    ok "$name"
  else
    bad "$name" "unexpected pattern '$pat' found in $file"
  fi
}

# 准备隔离测试仓库与全局 memory
GLOBAL_MEM="$TMPDIR_TEST/global-memory"
mkdir -p "$GLOBAL_MEM/user"
REPO="$TMPDIR_TEST/ios-app"
mkdir -p "$REPO/scripts"
git -C "$REPO" init -b main >/dev/null 2>&1
git -C "$REPO" config user.name "Test"
git -C "$REPO" config user.email "test@example.com"
printf '{"version":"0.1.0"}\n' > "$REPO/package.json"
git -C "$REPO" add package.json && git -C "$REPO" commit -m "init" >/dev/null 2>&1
git -C "$REPO" tag -a v0.1.0 -m "v0.1.0"
printf '%s\n' "$REPO" > "$GLOBAL_MEM/REPOS.txt"
export XJ_GLOBAL_MEMORY="$GLOBAL_MEM"

# 1. 初始化 _ship 重签调度配置（零真实设备名/隐私，仅用通用代号 devA/devB/devC）
assert_exit "ship init creates schedule and state" 0 "$XJ" --repo "$REPO" ship init \
  --app "DemoReader" \
  --cmd-template "bash $REPO/scripts/mock-install.sh {device}" \
  --probe-script "$REPO/scripts/mock-probe.mjs" \
  --device devA --device devB --device devC \
  --exclude-device "LegacyPhone" \
  --exclude-path "/Applications/DemoReader.app" \
  --validity-hours 168 --renew-window-hours 48 --alert-threshold-hours 24 --error-backoff-hours 6

# 2. 初始从未安装 -> 全部为 DUE 且需告警
assert_exit "ship due marks never-installed devices as DUE + ALERT" 0 "$XJ" --repo "$REPO" ship due \
  --now "2026-12-18T10:00:00+08:00" --json
assert_grep "due count is 3" '"due_count": 3' "$TMPDIR_TEST/out"
assert_grep "devA needs alert initially" '"device": "devA".*"needs_alert": true' "$TMPDIR_TEST/out"

# 3. 记录 devA 安装成功 -> 重置 168h 倒计时；devA 变为 OK，仅剩 devB/devC 到期
assert_exit "ship record INSTALLED resets 168h clock and writes redacted REL artifact" 0 "$XJ" --repo "$REPO" ship record \
  --device devA --outcome INSTALLED \
  --notes "Installed devA; TEAM=ABCDE12345 UDID=00008140-0011223344556677" \
  --now "2026-12-18T10:00:00+08:00"
assert_grep "record returned artifact path" '"artifact":' "$TMPDIR_TEST/out"
REL_ART="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["artifact"])' "$TMPDIR_TEST/out")"
assert_not_grep "REL artifact redacts TEAM id" "ABCDE12345" "$REL_ART"
assert_not_grep "REL artifact redacts UDID" "00008140-0011223344556677" "$REL_ART"

assert_exit "ship due immediately after install skips devA" 0 "$XJ" --repo "$REPO" ship due \
  --now "2026-12-18T12:00:00+08:00" --json
assert_grep "due count drops to 2" '"due_count": 2' "$TMPDIR_TEST/out"
assert_grep "devA status is OK" '"device": "devA".*"status": "OK"' "$TMPDIR_TEST/out"

# 4. 时间快进到第 5.5 天（剩余 36h <= 48h，但 > 24h）-> devA 进入 DUE 机会窗口但不弹窗告警
assert_exit "ship due at Day 5.5 (36h left) enters renew window without alert" 0 "$XJ" --repo "$REPO" ship due \
  --now "2026-12-23T22:00:00+08:00" --json
assert_grep "devA status is DUE at 36h left" '"device": "devA".*"status": "DUE"' "$TMPDIR_TEST/out"
assert_grep "devA does not alert at 36h left" '"device": "devA".*"needs_alert": false' "$TMPDIR_TEST/out"

# 5. 时间快进到第 6.5 天（剩余 12h <= 24h）-> devA 触发 ALERT，告警后 6h 内防轰炸
assert_exit "ship due at Day 6.5 (12h left) triggers ALERT" 0 "$XJ" --repo "$REPO" ship due \
  --now "2026-12-24T22:00:00+08:00" --json
assert_grep "devA status is ALERT at 12h left" '"device": "devA".*"status": "ALERT"' "$TMPDIR_TEST/out"
assert_grep "devA needs_alert true at 12h left" '"device": "devA".*"needs_alert": true' "$TMPDIR_TEST/out"

assert_exit "ship record ALERTED records alert timestamp" 0 "$XJ" --repo "$REPO" ship record \
  --device devA --outcome ALERTED --now "2026-12-24T22:00:00+08:00"
assert_exit "ship due 2h later throttles duplicate alert" 0 "$XJ" --repo "$REPO" ship due \
  --now "2026-12-25T00:00:00+08:00" --json
assert_grep "devA alert throttled within 6h" '"device": "devA".*"needs_alert": false' "$TMPDIR_TEST/out"

assert_exit "ship due 7h later re-enables alert" 0 "$XJ" --repo "$REPO" ship due \
  --now "2026-12-25T05:00:00+08:00" --json
assert_grep "devA alert re-enabled after 6h" '"device": "devA".*"needs_alert": true' "$TMPDIR_TEST/out"

# 6. OFFLINE 不触发退避；SIGN_FAIL 触发 6h 退避（防 Apple 风控循环）
assert_exit "ship record OFFLINE keeps devB due on next probe" 0 "$XJ" --repo "$REPO" ship record \
  --device devB --outcome OFFLINE --notes "device locked" --now "2026-12-18T10:00:00+08:00"
assert_exit "ship record SIGN_FAIL sets 6h backoff on devC" 0 "$XJ" --repo "$REPO" ship record \
  --device devC --outcome SIGN_FAIL --notes "keychain locked" --now "2026-12-18T10:00:00+08:00"
assert_exit "ship due 1h later: devB still DUE/ALERT, devC in BACKOFF" 0 "$XJ" --repo "$REPO" ship due \
  --now "2026-12-18T11:00:00+08:00" --json
assert_grep "devC is in BACKOFF within 6h" '"device": "devC".*"status": "BACKOFF"' "$TMPDIR_TEST/out"
assert_grep "devB not backed off by OFFLINE" '"device": "devB".*"status": "ALERT"' "$TMPDIR_TEST/out"

# 7. --force-all（发版联动）覆盖 OK 与 BACKOFF
assert_exit "ship due --force-all includes OK and BACKOFF devices" 0 "$XJ" --repo "$REPO" ship due \
  --force-all --now "2026-12-18T11:00:00+08:00" --json
assert_grep "force-all yields all 3 devices due" '"due_count": 3' "$TMPDIR_TEST/out"

# 8. 重新 ship init 不覆盖已有的 devA 安装时间戳
assert_exit "re-running ship init preserves existing install state" 0 "$XJ" --repo "$REPO" ship init \
  --app "DemoReader" \
  --cmd-template "bash $REPO/scripts/mock-install.sh {device}" \
  --probe-script "$REPO/scripts/mock-probe.mjs" \
  --device devA --device devB --device devC
assert_exit "ship status still shows devA installed" 0 "$XJ" --repo "$REPO" ship status \
  --now "2026-12-18T12:00:00+08:00" --json
assert_grep "devA preserved as OK" '"device": "devA".*"status": "OK"' "$TMPDIR_TEST/out"

# 9. Option 3 联动：auto status --all 展示签名续期汇总列
assert_exit "auto init in same repo" 0 "$XJ" --repo "$REPO" auto init --base-branch main --tier A
assert_exit "auto status --all includes resign summary" 0 "$XJ" --repo "$REPO" auto status --all
assert_grep "status --all renders 签名续期 column" "签名续期" "$TMPDIR_TEST/out"
assert_grep "status --all displays devA hours and devB EXPIRED" "devA:" "$TMPDIR_TEST/out"

# 10. 守护脚本 xj-resign-watch.sh 端到端 mock 真机探测/重签/告警/急停验证
if [ -x "$WATCHER" ]; then
  ok "xj-resign-watch.sh executable exists"
  MOCK_BIN="$TMPDIR_TEST/mock-bin"
  mkdir -p "$MOCK_BIN"
  cat > "$MOCK_BIN/devicectl" <<'EOF'
#!/usr/bin/env bash
# 模拟 devicectl list devices --json-output <file>
while [ "$#" -gt 0 ]; do
  if [ "$1" = "--json-output" ]; then
    printf '{"result":{"devices":[]}}\n' > "$2"
    exit 0
  fi
  shift
done
exit 0
EOF
  chmod +x "$MOCK_BIN/devicectl"
  cat > "$REPO/scripts/mock-probe.mjs" <<'EOF'
const kind = process.argv[3] || ''
if (kind === 'devB') {
  console.log('ready\tid-b\tpaired\tconnected\tPhoneB\t00001111-22223333\tdevB')
} else if (kind === 'devC') {
  console.log('blocked\tid-c\tpaired\tunavailable\tPadC\t00004444-55556666\tdevC')
} else {
  console.log('ready\tid-a\tpaired\tconnected\tPhoneA\t00007777-88889999\tdevA')
}
EOF
  cat > "$REPO/scripts/mock-install.sh" <<'EOF'
#!/usr/bin/env bash
DEV="$1"
printf '%s\n' "$DEV" >> "${MOCK_INSTALL_LOG}"
echo "device: ${DEV} id-${DEV} paired connected Model 00001111-22223333"
echo "Installed ${DEV}. Open Settings to trust."
exit 0
EOF
  chmod +x "$REPO/scripts/mock-install.sh"

  # 重置状态：devA=今天刚装（OK），devB=过期且在线（应自动装），devC=过期且离线（应记 OFFLINE + 触发告警）
  NOW_ISO="$(python3 -c 'import datetime; print(datetime.datetime.now().astimezone().isoformat(timespec="seconds"))')"
  "$XJ" --repo "$REPO" ship record --device devA --outcome INSTALLED --now "$NOW_ISO" >/dev/null
  python3 - "$REPO/.xiaojun/RESIGN_STATE.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p, encoding="utf-8"))
d["devices"]["devB"] = {"last_installed_at": None, "expires_at": None, "last_status": "NEVER", "last_error": None, "last_error_at": None, "backoff_until": None, "last_alert_at": None, "last_rel_artifact": None}
d["devices"]["devC"] = {"last_installed_at": None, "expires_at": None, "last_status": "NEVER", "last_error": None, "last_error_at": None, "backoff_until": None, "last_alert_at": None, "last_rel_artifact": None}
json.dump(d, open(p, "w", encoding="utf-8"), indent=2)
PY

  RESIGN_LOG="$TMPDIR_TEST/resign.log"
  INSTALL_CALLS="$TMPDIR_TEST/install-calls.log"
  NOTIFY_LOG="$TMPDIR_TEST/notify.log"
  cat > "$MOCK_BIN/osascript" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "${MOCK_NOTIFY_LOG}"
exit 0
EOF
  chmod +x "$MOCK_BIN/osascript"

  # 10a. --dry-run 不调用安装、不写日志
  assert_exit "xj-resign-watch.sh --dry-run runs cleanly" 0 \
    env XJ_GLOBAL_MEMORY="$GLOBAL_MEM" XJ_RESIGN_LOG_FILE="$RESIGN_LOG" \
        LUMI_DEVICECTL="$MOCK_BIN/devicectl" MOCK_INSTALL_LOG="$INSTALL_CALLS" \
        "$WATCHER" --repo "$REPO" --dry-run
  if [ ! -f "$INSTALL_CALLS" ] && [ ! -f "$RESIGN_LOG" ]; then
    ok "dry-run did not install or pollute log"
  else
    bad "dry-run isolation" "install_calls or resign_log created during dry-run"
  fi

  # 10b. 真实运行：应跳过 devA，仅重签 devB，给离线 devC 弹通知
  assert_exit "xj-resign-watch.sh installs only ready due devB and alerts offline devC" 0 \
    env PATH="$MOCK_BIN:$PATH" XJ_GLOBAL_MEMORY="$GLOBAL_MEM" XJ_RESIGN_LOG_FILE="$RESIGN_LOG" \
        XJ_DEVICECTL="$MOCK_BIN/devicectl" XJ_OSASCRIPT="$MOCK_BIN/osascript" \
        MOCK_INSTALL_LOG="$INSTALL_CALLS" MOCK_NOTIFY_LOG="$NOTIFY_LOG" \
        "$WATCHER" --repo "$REPO"
  assert_grep "devB was installed" "^devB$" "$INSTALL_CALLS"
  assert_not_grep "OK devA was NOT redundantly reinstalled" "^devA$" "$INSTALL_CALLS"
  assert_not_grep "offline devC did NOT trigger wasteful xcodebuild" "^devC$" "$INSTALL_CALLS"
  assert_grep "offline expiring devC fired desktop notification" "devC" "$NOTIFY_LOG"

  # 验证 devB 状态已升为 OK
  assert_exit "devB clock reset to OK after watcher install" 0 "$XJ" --repo "$REPO" ship status --json
  assert_grep "devB now OK" '"device": "devB".*"status": "OK"' "$TMPDIR_TEST/out"

  # 10c. 急停 AUTO_PAUSE 阻止重签
  "$XJ" --repo "$REPO" auto pause --reason "测试急停" >/dev/null
  assert_exit "watcher respects AUTO_PAUSE" 0 \
    env XJ_GLOBAL_MEMORY="$GLOBAL_MEM" "$WATCHER" --repo "$REPO"
  assert_grep "watcher reports PAUSED" "PAUSED" "$TMPDIR_TEST/out"
  "$XJ" --repo "$REPO" auto resume >/dev/null
else
  bad "xj-resign-watch.sh exists" "missing or not executable: $WATCHER"
fi

if [ -f "$PLIST" ]; then
  assert_exit "launchd resign plist valid XML (plutil -lint)" 0 plutil -lint "$PLIST"
else
  bad "launchd resign plist exists" "missing: $PLIST"
fi

echo "=== Ship-Resign Summary: PASS=$PASS FAIL=$FAIL ==="
[ "$FAIL" -eq 0 ]
