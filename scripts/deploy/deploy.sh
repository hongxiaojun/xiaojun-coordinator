#!/usr/bin/env bash
set -euo pipefail

HOST="${1:?usage: deploy.sh <ssh-host>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

echo "==> [1/6] 打包 git bundle（${ROOT}）"
git -C "$ROOT" bundle create "$STAGE/xiaojun-coordinator.bundle" main
ls -lh "$STAGE/xiaojun-coordinator.bundle" | awk '{print "    bundle:", $5}'

echo "==> [2/6] 打包 agent 入口"
mkdir -p "$STAGE/agents"
cp "$HOME"/.claude/agents/*.md "$STAGE/agents/"
echo "    agents: $(ls -1 "$STAGE/agents" | wc -l | tr -d ' ') 个"

echo "==> [3/6] 传输到 $HOST"
scp -q "$STAGE/xiaojun-coordinator.bundle" "$HOST:~/"
ssh "$HOST" 'rm -rf ~/agents-incoming'
scp -q -r "$STAGE/agents" "$HOST:~/agents-incoming"

echo "==> [4/6] 克隆仓库（保留 git 历史）"
ssh "$HOST" 'set -e
  if [ -d ~/xiaojun-coordinator/.git ]; then
    echo "    已存在，跳过 clone"
  else
    git clone ~/xiaojun-coordinator.bundle ~/xiaojun-coordinator
    cd ~/xiaojun-coordinator && git remote set-url origin git@github.com:hongxiaojun/xiaojun-coordinator.git
  fi'

echo "==> [5/6] 执行 install.sh（建 skills 软链）"
ssh "$HOST" 'cd ~/xiaojun-coordinator && ./install.sh 2>&1 | sed "s/^/    /"'

echo "==> [6/6] 安装 agent 入口到 ~/.claude/agents"
ssh "$HOST" 'set -e
  mkdir -p ~/.claude/agents
  cp ~/agents-incoming/*.md ~/.claude/agents/
  rm -rf ~/agents-incoming ~/xiaojun-coordinator.bundle
  echo "    已安装 $(ls -1 ~/.claude/agents/*.md | wc -l | tr -d " ") 个 agent"'

echo
echo "==> 部署完成"
