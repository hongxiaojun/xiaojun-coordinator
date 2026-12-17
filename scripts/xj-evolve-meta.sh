#!/usr/bin/env bash
# xj-evolve-meta.sh — 双周/周度 RSI-4 元进化调度器（黄金真题盲测 + Evolution PR 生成）
#
# 用法：
#   xj-evolve-meta.sh [--repo DIR] [--date YYYY-MM-DD] [--mutation-target PATH] [--summary TEXT] [--no-judge] [--judge codebuddy|codex]
#
# 铁律：
# - 自动变异严禁触碰 L0 宪法不可变核（由 xj evolve meta 代码锁强制拦截）。
# - 仅允许异构盲评裁判（CodeBuddy / Codex）进行 A/B 盲评，严禁 Grok / Claude 自评。

set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:${HOME}/.npm-global/bin:${HOME}/.local/bin:${HOME}/.grok/bin:${HOME}/Library/pnpm:${HOME}/.cargo/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
XJ="${ROOT}/scripts/xj"
REPO="${ROOT}"
TARGET_DATE="$(date '+%Y-%m-%d')"
MUT_TARGET="playbooks/_pm.md"
MUT_SUMMARY=""
NO_JUDGE=0
PREF_JUDGE="${XJ_JUDGE_BIN:-}"
LOCK="/tmp/xiaojun-evolve-meta.lock"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --repo)            REPO="$2"; shift 2 ;;
    --date)            TARGET_DATE="$2"; shift 2 ;;
    --mutation-target) MUT_TARGET="$2"; shift 2 ;;
    --summary)         MUT_SUMMARY="$2"; shift 2 ;;
    --no-judge)        NO_JUDGE=1; shift ;;
    --judge)           PREF_JUDGE="$2"; shift 2 ;;
    -h|--help)
      echo "用法: xj-evolve-meta.sh [--repo DIR] [--date YYYY-MM-DD] [--mutation-target PATH] [--summary TEXT] [--no-judge] [--judge codebuddy|codex]"
      exit 0
      ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
done

if ! mkdir "${LOCK}" 2>/dev/null; then
  if [ -n "$(find "${LOCK}" -maxdepth 0 -mmin +60 2>/dev/null)" ] && rmdir "${LOCK}" 2>/dev/null; then
    mkdir "${LOCK}" 2>/dev/null || exit 0
  else
    exit 0
  fi
fi
trap 'rmdir "${LOCK}" 2>/dev/null || true' EXIT

# 1. 先验黄金真题库完整性
"${XJ}" --repo "${REPO}" evals validate >/dev/null || {
  echo "FAIL golden eval suite validation failed" >&2
  exit 1
}

# 2. 生成 1 页 Evolution PR + 脱敏盲评回放包（带 L0 锁检查）
CMD=("${XJ}" --repo "${REPO}" evolve meta --date "${TARGET_DATE}" --mutation-target "${MUT_TARGET}")
if [ -n "${MUT_SUMMARY}" ]; then
  CMD+=(--summary "${MUT_SUMMARY}")
fi
META_JSON="$("${CMD[@]}")" || exit 1

META_PACK="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["meta_judge_pack"])' "${META_JSON}")"
EVOL_PR="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["evolution_pr"])' "${META_JSON}")"
BRIEF="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["brief"])' "${META_JSON}")"
COMPACT_DATE="${TARGET_DATE//-/}"
VERDICT_PATH="$(dirname "${META_PACK}")/META-VERDICT-${COMPACT_DATE}.md"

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
    PROMPT_TEXT="你是跨模型元进化对抗盲评裁判（${JUDGE_NAME}）。只读评估以下 A/B 黄金真题包，严惩拍马屁与冗长，按文末要求输出五维 JSON 评分与一句话裁决，禁止修改文件：${META_PACK}"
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
        echo "# META-VERDICT-${COMPACT_DATE} (blind judge: ${JUDGE_NAME})"
        echo
        cat "${VERDICT_PATH}.tmp"
      } >"${VERDICT_PATH}"
      JUDGE_STATUS="JUDGED_BY_${JUDGE_NAME}"
    else
      JUDGE_STATUS="JUDGE_FAILED_RC_${JRC}"
    fi
    rm -f "${VERDICT_PATH}.tmp" "${VERDICT_PATH}.err"
  else
    JUDGE_STATUS="PENDING_LOCAL_CLI"
  fi
fi

echo "${BRIEF}"
echo "judge_status=${JUDGE_STATUS} evolution_pr=${EVOL_PR} meta_judge_pack=${META_PACK}"
exit 0
