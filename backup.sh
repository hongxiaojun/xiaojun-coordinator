#!/bin/bash
# 每日自动备份：把框架代码与 .xiaojun/artifacts 产物提交并推到私有远程。
# 由 crontab 调用，见 `crontab -l`。手动执行等价于跑一次备份。
#
# 设计取舍：
# - 幂等：没改动就只记 CLEAN，不产生空提交。
# - 自愈：提交成功但推送失败时，下次运行会重试推送（HEAD 领先 origin/main）。
# - 可见：成功写日志，失败写日志 + 弹系统通知，不静默吞掉。

set -uo pipefail
export PATH=/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin

REPO="$HOME/xiaojun-coordinator"
LOG="$HOME/Library/Logs/xiaojun-backup.log"
LOCK=/tmp/xiaojun-backup.lock

mkdir -p "$(dirname "$LOG")"
log() { printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >>"$LOG"; }

fail() {
  log "FAIL $*"
  /usr/bin/osascript -e "display notification \"$*\" with title \"xiaojun 备份失败\"" \
    >/dev/null 2>&1 || true
  exit 1
}

# macOS 没有 flock，用 mkdir 做原子锁；超过 60 分钟的锁视为进程被杀残留
if ! mkdir "$LOCK" 2>/dev/null; then
  if [ -n "$(find "$LOCK" -maxdepth 0 -mmin +60 2>/dev/null)" ] && rmdir "$LOCK" 2>/dev/null; then
    mkdir "$LOCK" 2>/dev/null || { log "SKIP 抢锁失败"; exit 0; }
    log "STALE 清理超过 60 分钟的残留锁"
  else
    log "SKIP 已有实例在跑"
    exit 0
  fi
fi
trap 'rmdir "$LOCK" 2>/dev/null' EXIT

cd "$REPO" 2>/dev/null || fail "仓库目录不存在：$REPO"
git rev-parse --git-dir >/dev/null 2>&1 || fail "不是 git 仓库：$REPO"

if [ -n "$(git status --porcelain)" ]; then
  git add -A || fail "git add 失败"
  git commit -q -m "backup: $(date '+%Y-%m-%d') 自动备份" || fail "git commit 失败"
  log "COMMIT $(git rev-parse --short HEAD) $(git diff --name-only HEAD~1 HEAD | wc -l | tr -d ' ') 个文件"
else
  log "CLEAN 无改动"
fi

if [ -n "$(git log --oneline origin/main..HEAD 2>/dev/null)" ]; then
  git push -q origin main 2>>"$LOG" || fail "git push 失败，下次运行自动重试"
  log "PUSH   ok $(git rev-parse --short HEAD)"
else
  log "PUSH   skip 已同步"
fi
