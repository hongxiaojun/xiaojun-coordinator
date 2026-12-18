#!/usr/bin/env bash
# xj-resign-watch.sh — _ship 非付费开发者账号 7 天机会窗口自动重签守护器（Option 3）
#
# 用法：
#   xj-resign-watch.sh [--repo DIR] [--on-release] [--dry-run] [--no-notify]
#
# 安全铁律：
# - 仅调用项目本地 .xiaojun/RESIGN_SCHEDULE.json 已登记入口，不修改业务仓源码或签名脚本。
# - 每台设备独立 7 天时钟：剩余 >48h 直接退出零开销；<=48h 先轻量探测设备 ready 再重签。
# - 离线记 OFFLINE（下轮 2h 机会重试）；签名/编译失败记 6h 退避（防 Apple 风控死循环）。
# - 剩余 <=24h 仍未就绪则发 macOS 桌面提醒（6h 防轰炸）；遵守 .xiaojun/AUTO_PAUSE 急停。

set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:${HOME}/.npm-global/bin:${HOME}/.local/bin:${HOME}/.grok/bin:${HOME}/Library/pnpm:${HOME}/.cargo/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"
export DEVELOPER_DIR="${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
XJ="${ROOT}/scripts/xj"
REPO=""
ON_RELEASE=0
DRY_RUN=0
NO_NOTIFY=0

while [ "$#" -gt 0 ]; do
  case "$1" in
    --repo)       REPO="$2"; shift 2 ;;
    --on-release) ON_RELEASE=1; shift ;;
    --dry-run)    DRY_RUN=1; shift ;;
    --no-notify)  NO_NOTIFY=1; shift ;;
    -h|--help)
      echo "用法: xj-resign-watch.sh [--repo DIR] [--on-release] [--dry-run] [--no-notify]"
      exit 0
      ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
done

if [ -n "${XJ_RESIGN_LOG_FILE:-}" ]; then
  LOG_FILE="${XJ_RESIGN_LOG_FILE}"
elif [ "$(uname -s)" = "Darwin" ]; then
  LOG_FILE="${HOME}/Library/Logs/xiaojun-resign.log"
else
  LOG_FILE="${XDG_STATE_HOME:-${HOME}/.local/state}/xiaojun/xiaojun-resign.log"
fi

# 若未显式传 --repo，遍历 memory/REPOS.txt 中已登记 RESIGN_SCHEDULE.json 的项目
if [ -z "${REPO}" ]; then
  REG="${XJ_GLOBAL_MEMORY:-${ROOT}/memory}/REPOS.txt"
  if [ ! -f "${REG}" ]; then
    exit 0
  fi
  RC_ALL=0
  while IFS= read -r line; do
    case "${line}" in
      ""|\#*) continue ;;
    esac
    p="${line/#\~/${HOME}}"
    if [ -f "${p}/.xiaojun/RESIGN_SCHEDULE.json" ]; then
      ARGS=(--repo "${p}")
      [ "${ON_RELEASE}" -eq 1 ] && ARGS+=(--on-release)
      [ "${DRY_RUN}" -eq 1 ] && ARGS+=(--dry-run)
      [ "${NO_NOTIFY}" -eq 1 ] && ARGS+=(--no-notify)
      "${BASH_SOURCE[0]}" "${ARGS[@]}" || RC_ALL=1
    fi
  done < "${REG}"
  exit "${RC_ALL}"
fi

if [ ! -f "${REPO}/.xiaojun/RESIGN_SCHEDULE.json" ]; then
  exit 0
fi

REPO_NAME="$(basename "${REPO}")"
if [ -f "${REPO}/.xiaojun/AUTO_PAUSE" ]; then
  echo "RESIGN_PAUSED repo=${REPO_NAME}（存在 .xiaojun/AUTO_PAUSE，已跳过）"
  exit 0
fi

LOCK="/tmp/xiaojun-resign-${REPO_NAME}.lock"
if ! mkdir "${LOCK}" 2>/dev/null; then
  if [ -n "$(find "${LOCK}" -maxdepth 0 -mmin +90 2>/dev/null)" ] && rmdir "${LOCK}" 2>/dev/null; then
    mkdir "${LOCK}" 2>/dev/null || exit 0
  else
    echo "SKIP repo=${REPO_NAME} 已有重签实例运行中"
    exit 0
  fi
fi
cleanup() { rmdir "${LOCK}" 2>/dev/null || true; }
trap cleanup EXIT

DUE_ARGS=(--repo "${REPO}" ship due --json)
[ "${ON_RELEASE}" -eq 1 ] && DUE_ARGS+=(--force-all)
DUE_JSON="$("${XJ}" "${DUE_ARGS[@]}")" || exit 1

DUE_COUNT="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("due_count",0))' "${DUE_JSON}")"
APP_NAME="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("app_name","App"))' "${DUE_JSON}")"
CMD_TPL="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("command_template",""))' "${DUE_JSON}")"
PROBE_SCRIPT="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("probe_script") or "")' "${DUE_JSON}")"

if [ "${DUE_COUNT}" -eq 0 ]; then
  echo "重签巡检（${APP_NAME}）：全部设备均在有效期内，零开销跳过。"
  exit 0
fi

if [ "${DRY_RUN}" -eq 1 ]; then
  DUE_LIST="$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); print(",".join(x["device"] for x in d["devices"] if x.get("due")))' "${DUE_JSON}")"
  echo "重签演练（${APP_NAME}）：到期/窗口设备=${DUE_LIST}，dry_run 未执行安装。"
  exit 0
fi

DEVICECTL="${XJ_DEVICECTL:-${DEVELOPER_DIR}/usr/bin/devicectl}"

notify_user() {
  local title="$1" msg="$2"
  [ "${NO_NOTIFY}" -eq 1 ] && return 0
  local osa="${XJ_OSASCRIPT:-osascript}"
  if command -v "${osa}" >/dev/null 2>&1 || [ -x "${osa}" ]; then
    local esc_t esc_m
    esc_t="${title//\"/\\\"}"
    esc_m="${msg//\"/\\\"}"
    "${osa}" -e "display notification \"${esc_m}\" with title \"${esc_t}\"" >/dev/null 2>&1 || true
  fi
}

probe_device_ready() {
  local dev="$1"
  if [ -z "${PROBE_SCRIPT}" ] || [ ! -f "${PROBE_SCRIPT}" ] || [ ! -x "${DEVICECTL}" ]; then
    echo "ready"
    return 0
  fi
  local tmp_list line ready dev_id
  tmp_list="$(mktemp "${TMPDIR:-/tmp}/xj-devlist.XXXXXX")"
  if ! "${DEVICECTL}" list devices --json-output "${tmp_list}" >/dev/null 2>&1; then
    rm -f "${tmp_list}"
    echo "offline"
    return 0
  fi
  line="$(node "${PROBE_SCRIPT}" "${tmp_list}" "${dev}" 2>/dev/null | head -n 1 || true)"
  rm -f "${tmp_list}"
  ready="$(printf '%s' "${line}" | awk -F'\t' '{print $1}')"
  dev_id="$(printf '%s' "${line}" | awk -F'\t' '{print $2}')"
  # 若仅是 developer tunnel 休眠（blocked），尝试轻量唤醒一次后再复测
  if [ "${ready}" = "blocked" ] && [ -n "${dev_id}" ]; then
    "${DEVICECTL}" device info details --device "${dev_id}" >/dev/null 2>&1 || true
    tmp_list="$(mktemp "${TMPDIR:-/tmp}/xj-devlist.XXXXXX")"
    if "${DEVICECTL}" list devices --json-output "${tmp_list}" >/dev/null 2>&1; then
      line="$(node "${PROBE_SCRIPT}" "${tmp_list}" "${dev}" 2>/dev/null | head -n 1 || true)"
      ready="$(printf '%s' "${line}" | awk -F'\t' '{print $1}')"
    fi
    rm -f "${tmp_list}"
  fi
  if [ "${ready}" = "ready" ]; then
    echo "ready"
  else
    echo "offline"
  fi
}

STAMP="$(date +%Y%m%d-%H%M%S)"
REL_DIR="${REPO}/.xiaojun/artifacts/release"
mkdir -p "${REL_DIR}" 2>/dev/null || true

INSTALLED_N=0
OFFLINE_N=0
FAILED_N=0

# 逐台处理进入续签窗口的设备
while IFS=$'\t' read -r DEV STATUS REM_H NEEDS_ALERT; do
  [ -z "${DEV}" ] && continue
  PROBE_STATE="$(probe_device_ready "${DEV}")"
  if [ "${PROBE_STATE}" != "ready" ]; then
    OFFLINE_N=$((OFFLINE_N + 1))
    "${XJ}" --repo "${REPO}" ship record --device "${DEV}" --outcome OFFLINE \
      --notes "probe=${PROBE_STATE} (rem=${REM_H}h)" >/dev/null 2>&1 || true
    if [ "${NEEDS_ALERT}" = "true" ]; then
      if [ "${REM_H}" = "None" ] || [ "${REM_H}" = "null" ]; then
        MSG="${APP_NAME} 在设备 ${DEV} 尚未续签或已过期，请解锁并连上 Wi-Fi/数据线，_ship 将自动重签。"
      else
        MSG="${APP_NAME} 在设备 ${DEV} 签名剩余 ${REM_H} 小时过期，请解锁并连上 Wi-Fi/数据线，_ship 将自动重签。"
      fi
      notify_user "_ship 签名告警（${APP_NAME}）" "${MSG}"
      "${XJ}" --repo "${REPO}" ship record --device "${DEV}" --outcome ALERTED >/dev/null 2>&1 || true
    fi
    continue
  fi

  # 设备就绪 -> 执行已登记入口命令
  RUN_CMD="${CMD_TPL//\{device\}/${DEV}}"
  RAW_LOG="${REL_DIR}/RAW-RESIGN-${STAMP}-${DEV}.log"
  CMD_RC=0
  (cd "${REPO}" && eval "${RUN_CMD}") >"${RAW_LOG}" 2>&1 || CMD_RC=$?

  if [ "${CMD_RC}" -eq 0 ] && grep -q "Installed" "${RAW_LOG}" 2>/dev/null; then
    INSTALLED_N=$((INSTALLED_N + 1))
    SUMMARY_LINE="$(grep -E "^(device:|Installed )" "${RAW_LOG}" | head -n 6 | tr '\n' ' ')"
    "${XJ}" --repo "${REPO}" ship record --device "${DEV}" --outcome INSTALLED \
      --notes "${SUMMARY_LINE}" >/dev/null 2>&1 || true
    notify_user "_ship 自动重签完成（${APP_NAME}）" "设备 ${DEV} 已自动续签成功，7 天有效期已刷新。"
  else
    FAILED_N=$((FAILED_N + 1))
    ERR_TAIL="$(tail -n 8 "${RAW_LOG}" 2>/dev/null | tr '\n' ' ' | cut -c 1-240)"
    OUTCOME="BUILD_FAIL"
    if grep -qiE "provisioning|codesign|keychain|signing|certificate|apple id" "${RAW_LOG}" 2>/dev/null; then
      OUTCOME="SIGN_FAIL"
    fi
    "${XJ}" --repo "${REPO}" ship record --device "${DEV}" --outcome "${OUTCOME}" \
      --notes "rc=${CMD_RC} ${ERR_TAIL}" >/dev/null 2>&1 || true
    notify_user "_ship 重签失败已退避 6h（${APP_NAME}）" "设备 ${DEV} 失败（${OUTCOME}，rc=${CMD_RC}），已暂停重试 6h，旧 App 不受影响。"
  fi
done < <(python3 -c '
import json, sys
d = json.loads(sys.argv[1])
for x in d.get("devices", []):
    if x.get("due"):
        rem = x.get("remaining_hours")
        rem_s = "None" if rem is None else str(rem)
        na = "true" if x.get("needs_alert") else "false"
        dev = x.get("device", "")
        st = x.get("status", "")
        print(f"{dev}\t{st}\t{rem_s}\t{na}")
' "${DUE_JSON}")

BRIEF="重签简报（${APP_NAME}）：成功=${INSTALLED_N}，离线待机=${OFFLINE_N}，失败退避=${FAILED_N}。"
echo "${BRIEF}"
mkdir -p "$(dirname "${LOG_FILE}")" 2>/dev/null || true
printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "${BRIEF}" >> "${LOG_FILE}" 2>/dev/null || true
exit 0
