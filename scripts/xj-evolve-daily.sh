#!/usr/bin/env bash
# xj-evolve-daily.sh — 离线夜间 RSI 蒸馏与跨模型家族（CodeBuddy/Codex）对抗盲评调度器
#
# 由 launchd 每日 22:40 触发（位于 23:10 backup.sh 之前，使进化产物自动随备份落库）。
# 手动运行等价于执行一次夜间蒸馏。
#
# 用法：
#   xj-evolve-daily.sh [--repo DIR] [--date YYYY-MM-DD] [--no-judge] [--judge codebuddy|codex]
#
# 设计铁律（DEC-20261213-001）：
# - 执行与变异：Grok / Claude；对抗盲评：CodeBuddy / Codex（跨家族消除 +14% 同源偏差）。
# - 确定性蒸馏零 LLM 成本，必须永远成功；若无头 CLI 不可用则诚实标 PENDING_LOCAL_CLI，绝不造假。

set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:${HOME}/.npm-global/bin:${HOME}/.local/bin:${HOME}/.grok/bin:${HOME}/Library/pnpm:${HOME}/.cargo/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
XJ="${ROOT}/scripts/xj"
REPO="${ROOT}"
TARGET_DATE="$(date '+%Y-%m-%d')"
NO_JUDGE=0
PREF_JUDGE="${XJ_JUDGE_BIN:-}"
LOG="${HOME}/Library/Logs/xiaojun-evolve.log"
LOCK="/tmp/xiaojun-evolve.lock"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --repo)       REPO="$2"; shift 2 ;;
    --date)       TARGET_DATE="$2"; shift 2 ;;
    --no-judge)   NO_JUDGE=1; shift ;;
    --judge)      PREF_JUDGE="$2"; shift 2 ;;
    -h|--help)
      echo "用法: xj-evolve-daily.sh [--repo DIR] [--date YYYY-MM-DD] [--no-judge] [--judge codebuddy|codex]"
      exit 0
      ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
done

# 仅在非测试隔离模式下写宿主日志（测试传入临时 REPO 时可跳过写宿主 ~/Library/Logs）
CAN_LOG=1
if ! mkdir -p "$(dirname "${LOG}")" 2>/dev/null; then
  CAN_LOG=0
fi
log() {
  local msg="$*"
  if [ "${CAN_LOG}" -eq 1 ]; then
    printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "${msg}" >>"${LOG}" 2>/dev/null || true
  fi
}

# 原子锁（macOS 无 flock，沿用 backup.sh 的 mkdir 原子锁模式）
if ! mkdir "${LOCK}" 2>/dev/null; then
  if [ -n "$(find "${LOCK}" -maxdepth 0 -mmin +60 2>/dev/null)" ] && rmdir "${LOCK}" 2>/dev/null; then
    mkdir "${LOCK}" 2>/dev/null || { log "SKIP 抢锁失败"; exit 0; }
    log "STALE 清理超过 60 分钟的残留锁"
  else
    log "SKIP 已有进化实例在跑"
    exit 0
  fi
fi
trap 'rmdir "${LOCK}" 2>/dev/null || true' EXIT

# 1. 确定性夜间蒸馏（试用期扫尾 + 复发告警 + AIMD 通信密度 + 盲评包生成）
DAILY_JSON="$("${XJ}" --repo "${REPO}" evolve daily --date "${TARGET_DATE}")" || {
  log "FAIL xj evolve daily 执行失败"
  exit 1
}

JUDGE_INPUT="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["judge_input"])' "${DAILY_JSON}")"
BRIEF="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["brief"])' "${DAILY_JSON}")"
ALERTS="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["repeat_alerts"])' "${DAILY_JSON}")"
COMPACT_DATE="${TARGET_DATE//-/}"
VERDICT_PATH="$(dirname "${JUDGE_INPUT}")/JUDGE-VERDICT-${COMPACT_DATE}.md"

log "DISTILL ok repo=${REPO} date=${TARGET_DATE} alerts=${ALERTS}"

# 2. 跨模型家族对抗盲评（仅使用 CodeBuddy / Codex，禁止使用 Grok / Claude 自评）
find_judge_cli() {
  if [ -n "${PREF_JUDGE}" ] && command -v "${PREF_JUDGE}" >/dev/null 2>&1; then
    command -v "${PREF_JUDGE}"
    return 0
  fi
  for cand in codebuddy codex; do
    if command -v "${cand}" >/dev/null 2>&1; then
      command -v "${cand}"
      return 0
    fi
  done
  return 1
}

JUDGE_STATUS="SKIPPED_NO_JUDGE"
if [ "${NO_JUDGE}" -eq 0 ]; then
  if JUDGE_BIN="$(find_judge_cli)"; then
    JUDGE_NAME="$(basename "${JUDGE_BIN}")"
    PROMPT_TEXT="你是跨模型对抗盲评裁判（${JUDGE_NAME}）。只读评估以下文件并按文末要求输出≤400字结构化裁决，禁止修改任何文件：${JUDGE_INPUT}"
    set +e
    if [ "${JUDGE_NAME}" = "codex" ]; then
      "${JUDGE_BIN}" exec "${PROMPT_TEXT}" >"${VERDICT_PATH}.tmp" 2>"${VERDICT_PATH}.err"
      JRC=$?
    else
      "${JUDGE_BIN}" -p "${PROMPT_TEXT}" >"${VERDICT_PATH}.tmp" 2>"${VERDICT_PATH}.err"
      JRC=$?
    fi
    set -e
    if [ "${JRC}" -eq 0 ] && [ -s "${VERDICT_PATH}.tmp" ]; then
      {
        echo "# JUDGE-VERDICT-${COMPACT_DATE} (blind judge: ${JUDGE_NAME})"
        echo
        echo "- generated_at: $(date '+%Y-%m-%dT%H:%M:%S%z')"
        echo "- input: $(basename "${JUDGE_INPUT}")"
        echo
        cat "${VERDICT_PATH}.tmp"
      } >"${VERDICT_PATH}"
      JUDGE_STATUS="JUDGED_BY_${JUDGE_NAME}"
      log "JUDGE ok bin=${JUDGE_NAME} out=${VERDICT_PATH}"
    else
      JUDGE_STATUS="JUDGE_FAILED_RC_${JRC}"
      log "WARN judge failed bin=${JUDGE_NAME} rc=${JRC}"
    fi
    rm -f "${VERDICT_PATH}.tmp" "${VERDICT_PATH}.err"
  else
    JUDGE_STATUS="PENDING_LOCAL_CLI"
    log "INFO no codebuddy/codex in PATH; blind packet ready at ${JUDGE_INPUT}"
  fi
fi

# 3. 输出 <=100 字晨间简报与结果状态
echo "${BRIEF}"
echo "judge_status=${JUDGE_STATUS} judge_input=${JUDGE_INPUT}"
exit 0
