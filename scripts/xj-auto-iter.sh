#!/usr/bin/env bash
# xj-auto-iter.sh — 自治维护与自动迭代工厂每日调度器（Option 2 + Tier A）
#
# 用法：
#   xj-auto-iter.sh --repo DIR [--dry-run] [--no-llm] [--allow-push] [--finder codebuddy|codex] [--fixer grok|claude]
#
# 安全铁律：
# - 始终在独立临时 git worktree（基于 base_branch）内审查与发版，绝不触碰用户当前脏工作区或功能分支。
# - .xiaojun/AUTO_PAUSE 存在时立刻退出；QUIET_GREEN 收敛态在无新 P0 与无新提交时自动跳过空转。

set -uo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:${HOME}/.npm-global/bin:${HOME}/.local/bin:${HOME}/.grok/bin:${HOME}/Library/pnpm:${HOME}/.cargo/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"

if [ -n "${XJ_AUTO_LOG_FILE:-}" ]; then
  LOG_FILE="${XJ_AUTO_LOG_FILE}"
elif [ "$(uname -s)" = "Darwin" ]; then
  LOG_FILE="${HOME}/Library/Logs/xiaojun-auto-iter.log"
else
  LOG_FILE="${XDG_STATE_HOME:-${HOME}/.local/state}/xiaojun/xiaojun-auto-iter.log"
fi

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
XJ="${ROOT}/scripts/xj"
REPO=""
DRY_RUN=0
NO_LLM=0
ALLOW_PUSH=0
PREF_FINDER="${XJ_JUDGE_BIN:-}"
PREF_FIXER="${XJ_EXECUTOR_BIN:-}"

while [ "$#" -gt 0 ]; do
  case "$1" in
    --repo)       REPO="$2"; shift 2 ;;
    --dry-run)    DRY_RUN=1; shift ;;
    --no-llm)     NO_LLM=1; shift ;;
    --allow-push) ALLOW_PUSH=1; shift ;;
    --finder)     PREF_FINDER="$2"; shift 2 ;;
    --fixer)      PREF_FIXER="$2"; shift 2 ;;
    -h|--help)
      echo "用法: xj-auto-iter.sh --repo DIR [--dry-run] [--no-llm] [--allow-push] [--finder codebuddy|codex] [--fixer grok|claude]"
      exit 0
      ;;
    *) echo "未知参数: $1" >&2; exit 2 ;;
  esac
done

# 若未显式传 --repo，遍历 memory/REPOS.txt 中已初始化 AUTO_CONFIG.json 的所有维护期项目
if [ -z "${REPO}" ]; then
  REG="${XJ_GLOBAL_MEMORY:-${ROOT}/memory}/REPOS.txt"
  if [ ! -f "${REG}" ]; then
    echo "无 --repo 且未找到 ${REG}" >&2
    exit 0
  fi
  RC_ALL=0
  while IFS= read -r line; do
    case "${line}" in
      ""|\#*) continue ;;
    esac
    p="${line/#\~/${HOME}}"
    if [ -f "${p}/.xiaojun/AUTO_CONFIG.json" ]; then
      ARGS=(--repo "${p}")
      [ "${DRY_RUN}" -eq 1 ] && ARGS+=(--dry-run)
      [ "${NO_LLM}" -eq 1 ] && ARGS+=(--no-llm)
      [ "${ALLOW_PUSH}" -eq 1 ] && ARGS+=(--allow-push)
      [ -n "${PREF_FINDER}" ] && ARGS+=(--finder "${PREF_FINDER}")
      [ -n "${PREF_FIXER}" ] && ARGS+=(--fixer "${PREF_FIXER}")
      "${BASH_SOURCE[0]}" "${ARGS[@]}" || RC_ALL=1
    fi
  done < "${REG}"
  exit "${RC_ALL}"
fi

REPO_NAME="$(basename "${REPO}")"
LOCK="/tmp/xiaojun-auto-${REPO_NAME}.lock"

if [ -f "${REPO}/.xiaojun/AUTO_PAUSE" ]; then
  echo "AUTO_PAUSED repo=${REPO_NAME}（存在 .xiaojun/AUTO_PAUSE，已安全跳过）"
  exit 0
fi

if ! mkdir "${LOCK}" 2>/dev/null; then
  if [ -n "$(find "${LOCK}" -maxdepth 0 -mmin +90 2>/dev/null)" ] && rmdir "${LOCK}" 2>/dev/null; then
    mkdir "${LOCK}" 2>/dev/null || exit 0
  else
    echo "SKIP repo=${REPO_NAME} 已有自动迭代实例运行中"
    exit 0
  fi
fi

WT_DIR=""
cleanup() {
  if [ -n "${WT_DIR}" ] && [ -d "${WT_DIR}" ]; then
    git -C "${REPO}" worktree remove --force "${WT_DIR}" >/dev/null 2>&1 || true
    rm -rf "${WT_DIR}" >/dev/null 2>&1 || true
  fi
  rmdir "${LOCK}" 2>/dev/null || true
}
trap cleanup EXIT

# 1. 读取当前项目自治状态（QUIET_GREEN 无 P0 且 HEAD 未变时自动跳过，避免每日空转刷噪）
STATUS_JSON="$("${XJ}" --repo "${REPO}" auto status --json)" || exit 1
CUR_STATE="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("state","ACTIVE"))' "${STATUS_JSON}")"
P0_OPEN="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("p0_open",0))' "${STATUS_JSON}")"
P12_OPEN="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("p1_p2_open",0))' "${STATUS_JSON}")"
BASE_BR="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("base_branch","main"))' "${STATUS_JSON}")"
LATEST_TAG="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("latest_tag","v0.0.0"))' "${STATUS_JSON}")"

if [ "${CUR_STATE}" = "QUIET_GREEN" ] && [ "${P0_OPEN}" -eq 0 ] && [ "${P12_OPEN}" -eq 0 ]; then
  LAST_HEAD="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1])).get("last_clean_head") or "")' "${REPO}/.xiaojun/AUTO_STATE.json" 2>/dev/null || echo "")"
  CUR_HEAD="$(git -C "${REPO}" rev-parse "${BASE_BR}" 2>/dev/null || echo "")"
  if [ -n "${LAST_HEAD}" ] && [ "${LAST_HEAD}" = "${CUR_HEAD}" ]; then
    echo "${REPO_NAME} 处于 QUIET_GREEN 收敛态（0 P0 / 0 Bug，${BASE_BR} 无新提交），本次自动跳过空转。"
    exit 0
  fi
fi

# 2. 在独立只读/隔离 git worktree 上挂载干净的 base_branch（绝不动用户脏工作区）
WT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/xj-auto-wt-${REPO_NAME}.XXXXXX")"
rmdir "${WT_DIR}"
git -C "${REPO}" worktree add --detach "${WT_DIR}" "${BASE_BR}" >/dev/null 2>&1 || {
  echo "FAIL 无法从 ${BASE_BR} 创建隔离 worktree" >&2
  exit 1
}

# 若主仓有被 gitignore 的 node_modules，只读软链进临时 worktree，避免隔离跑单测重复下载依赖
if [ -d "${REPO}/node_modules" ] && [ ! -e "${WT_DIR}/node_modules" ] && git -C "${REPO}" check-ignore -q node_modules 2>/dev/null; then
  ln -s "${REPO}/node_modules" "${WT_DIR}/node_modules" 2>/dev/null || true
fi

# 3. 生成注入了已拒指纹 + XLEARN 校准的跨模型 Finder 审查包
PROMPT_JSON="$("${XJ}" --repo "${REPO}" auto finder-prompt)" || exit 1
FINDER_PROMPT="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1])["finder_prompt"])' "${PROMPT_JSON}")"

# 4. 检查队列最高优任务（P0_USER 绝对抢占！）
NEXT_JSON="$("${XJ}" --repo "${REPO}" auto next --json)" || exit 1
NEXT_ID="$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); print(d.get("item_id") or "")' "${NEXT_JSON}")"
NEXT_PRIO="$(python3 -c 'import json,sys; d=json.loads(sys.argv[1]); print(d.get("priority") or "")' "${NEXT_JSON}")"

find_bin() {
  local pref="$1"; shift
  if [ -n "${pref}" ] && command -v "${pref}" >/dev/null 2>&1; then
    command -v "${pref}"
    return 0
  fi
  for cand in "$@"; do
    if command -v "${cand}" >/dev/null 2>&1; then
      command -v "${cand}"
      return 0
    fi
  done
  return 1
}

STAMP="$(date +%Y%m%d-%H%M%S)"
RUN_LOG="${REPO}/.xiaojun/artifacts/auto/RUN-${STAMP}.log"
mkdir -p "$(dirname "${RUN_LOG}")" 2>/dev/null || true

ledger_sig() {
  python3 -c '
import hashlib, pathlib, sys
h = hashlib.sha256()
base = pathlib.Path(sys.argv[1]) / ".xiaojun"
for name in ("AUTO_BACKLOG.jsonl", "AUTO_STATE.json", "AUTO_DISPUTES.jsonl"):
    p = base / name
    h.update(name.encode())
    h.update(p.read_bytes() if p.exists() else b"")
print(h.hexdigest())
' "${REPO}" 2>/dev/null || echo ""
}

PRE_SIG="$(ledger_sig)"
PHASE_NOTE="dry_run"
if [ "${DRY_RUN}" -eq 0 ] && [ "${NO_LLM}" -eq 0 ]; then
  if [ -z "${NEXT_ID}" ]; then
    # 队列空 -> 唤醒异构 Finder（CodeBuddy / Codex）在隔离 worktree 只读审查
    if FINDER_BIN="$(find_bin "${PREF_FINDER}" codebuddy codex)"; then
      FINDER_NAME="$(basename "${FINDER_BIN}")"
      F_CMD="你是独立跨模型缺陷审查员（${FINDER_NAME}）。请先完整阅读审查包 ${FINDER_PROMPT}，再对隔离 worktree ${WT_DIR}（干净分支 ${BASE_BR}）进行严格只读代码与测试审查。铁律：1) 绝不修改源码，也不碰 ${REPO} 主工作区；2) 发现真实 P1_BUG 必须给出可复现证据或复现命令（No-Repro No-Bug），高杠杆 P2_OPT 须符合项目章程；3) 每条真问题通过命令 ${XJ} --repo ${REPO} auto propose --proposer ${FINDER_NAME} --priority P1_BUG|P2_OPT --owner _dev|_lead|_pm --title \"...\" --fingerprint \"<稳定短标识>\" --evidence \"...\" --repro-cmd \"...\" --files \"a,b\" --bump patch|minor 提交（至多提 3 条最硬核的）；4) 若确认无真问题，执行 ${XJ} --repo ${REPO} auto record-clean-audit；5) 最后用中文简报总结本次发现与已提单 ID。"
      if [ "${FINDER_NAME}" = "codex" ]; then
        printf '%s\n' "${F_CMD}" | "${FINDER_BIN}" exec -C "${WT_DIR}" --add-dir "${REPO}/.xiaojun" -s workspace-write - >"${RUN_LOG}" 2>&1
        LLM_RC=$?
      else
        # 通过 stdin 传入 prompt，避免 Commander 变长选项 --add-dir <directories...> 吞掉位置参数
        printf '%s\n' "${F_CMD}" | (cd "${WT_DIR}" && "${FINDER_BIN}" -p -y --no-session-persistence --add-dir "${REPO}" "${ROOT}") >"${RUN_LOG}" 2>&1
        LLM_RC=$?
      fi
      POST_SIG="$(ledger_sig)"
      if [ "${LLM_RC}" -ne 0 ]; then
        PHASE_NOTE="finder_${FINDER_NAME}_rc_${LLM_RC}"
      elif [ "${PRE_SIG}" = "${POST_SIG}" ]; then
        PHASE_NOTE="finder_${FINDER_NAME}_no_state_change"
      else
        PHASE_NOTE="audited_by_${FINDER_NAME}"
      fi
    else
      PHASE_NOTE="PENDING_FINDER_CLI"
    fi
  else
    # 队列非空（P0 优先）-> 唤醒执行修复方（Grok / Claude）按协议评估/修复
    if FIXER_BIN="$(find_bin "${PREF_FIXER}" grok claude)"; then
      FIXER_NAME="$(basename "${FIXER_BIN}")"
      PUSH_NOTE="本次未启用 --allow-push，发版步骤仅演练不推送远端。"
      [ "${ALLOW_PUSH}" -eq 1 ] && PUSH_NOTE="已启用 --allow-push，若通过二审且满足 Tier A patch 门禁，允许执行自动快进发版并推送 origin。"
      X_CMD="处理 ${REPO} 的最高优任务 ${NEXT_ID}（${NEXT_PRIO}）：按 ${ROOT}/protocols/auto-iter.md 在隔离 worktree ${WT_DIR} 执行评估（用 ${XJ} --repo ${REPO} auto triage --id ${NEXT_ID} --owner _dev|_lead|_pm --verdict ACCEPT|REJECT --reason \"...\" [--reason-code ...] [--evidence \"...\"]）。ACCEPT 则严格 TDD 先红后绿修复 + 跑全量测试 + 二审；REJECT 则填写硬理由与证据。${PUSH_NOTE} 绝不触碰 ${REPO} 主工作区。"
      if [ "${FIXER_NAME}" = "grok" ]; then
        "${FIXER_BIN}" -p "${X_CMD}" --cwd "${WT_DIR}" --add-dir "${REPO}" --add-dir "${ROOT}" --always-approve >"${RUN_LOG}" 2>&1
        LLM_RC=$?
      else
        printf '%s\n' "${X_CMD}" | (cd "${WT_DIR}" && "${FIXER_BIN}" -p --add-dir "${REPO}" "${ROOT}" --permission-mode acceptEdits) >"${RUN_LOG}" 2>&1
        LLM_RC=$?
      fi
      POST_SIG="$(ledger_sig)"
      if [ "${LLM_RC}" -ne 0 ]; then
        PHASE_NOTE="fixer_${FIXER_NAME}_rc_${LLM_RC}"
      elif [ "${PRE_SIG}" = "${POST_SIG}" ]; then
        PHASE_NOTE="fixer_${FIXER_NAME}_no_state_change"
      else
        PHASE_NOTE="dispatched_to_${FIXER_NAME}"
      fi
    else
      PHASE_NOTE="PENDING_FIXER_CLI"
    fi
  fi
fi

# 5. 刷新最新队列计数并输出 <=100 字简报（非 dry-run 时落盘日志）
POST_JSON="$("${XJ}" --repo "${REPO}" auto status --json 2>/dev/null || echo "${STATUS_JSON}")"
POST_STATE="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("state","ACTIVE"))' "${POST_JSON}")"
POST_P0="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("p0_open",0))' "${POST_JSON}")"
POST_P12="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("p1_p2_open",0))' "${POST_JSON}")"
POST_TAG="$(python3 -c 'import json,sys; print(json.loads(sys.argv[1]).get("latest_tag","v0.0.0"))' "${POST_JSON}")"
# Option 3 联动：若本轮产生了新版本 tag 且项目登记了 release_trigger=true 的签名续期表，顺手对在线设备做一次机会重签
if [ "${DRY_RUN}" -eq 0 ] && [ "${POST_TAG}" != "${LATEST_TAG}" ] && [ -f "${REPO}/.xiaojun/RESIGN_SCHEDULE.json" ] && [ -x "${ROOT}/scripts/xj-resign-watch.sh" ]; then
  REL_TRIG="$(python3 -c 'import json,sys; print("1" if json.load(open(sys.argv[1])).get("release_trigger", False) else "0")' "${REPO}/.xiaojun/RESIGN_SCHEDULE.json" 2>/dev/null || echo "0")"
  if [ "${REL_TRIG}" = "1" ]; then
    "${ROOT}/scripts/xj-resign-watch.sh" --repo "${REPO}" --on-release >/dev/null 2>&1 || true
  fi
fi
BRIEF="自动迭代简报（${REPO_NAME}）：状态 ${POST_STATE}，版本 ${POST_TAG}，P0=${POST_P0} / P1-P2=${POST_P12}，目标 ${NEXT_ID:-审查}，动作=${PHASE_NOTE}。"
echo "${BRIEF}"
if [ "${DRY_RUN}" -eq 0 ]; then
  mkdir -p "$(dirname "${LOG_FILE}")" 2>/dev/null || true
  printf '%s %s\n' "$(date '+%Y-%m-%dT%H:%M:%S%z')" "${BRIEF}" >> "${LOG_FILE}" 2>/dev/null || true
fi
exit 0
