#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
NAME="xiaojun-coordinator"

if [[ ! -f "$ROOT/AGENTS.md" || ! -f "$ROOT/SKILL.md" ]]; then
  echo "error: missing AGENTS.md or SKILL.md in $ROOT" >&2
  exit 1
fi

link_skill() {
  local skills_dir="$1"
  mkdir -p "$skills_dir"
  ln -sfn "$ROOT" "$skills_dir/$NAME"
  printf 'linked %s -> %s\n' "$skills_dir/$NAME" "$ROOT"
}

link_skill "$HOME/.claude/skills"
link_skill "$HOME/.codebuddy/skills"
link_skill "$HOME/.grok/skills"

# 安装 agent 入口（薄入口，读正本；入口正本在本仓库 agents/entries/）。
# 只为已装 CLI 或已有配置目录的 CLI 安装，软链保证仓库更新即生效。
for cli in .claude .codebuddy .grok; do
  cmd="${cli#.}"
  if ! command -v "$cmd" >/dev/null 2>&1 && [[ ! -d "$HOME/$cli" ]]; then
    continue
  fi
  agents_dir="$HOME/$cli/agents"
  mkdir -p "$agents_dir"
  for name in _xiaojun _mirror _watch _pm _lead _dev _tom _hw _ship; do
    src="$ROOT/agents/entries/$name.md"
    if [[ ! -f "$src" ]]; then
      echo "warning: missing entry source: $src" >&2
      continue
    fi
    ln -sfn "$src" "$agents_dir/$name.md"
  done
  printf 'installed %s/agents (9 entries)\n' "$HOME/$cli"
done

if [[ "$(uname -s)" == "Linux" ]] && command -v systemctl >/dev/null 2>&1 && [[ -d "$ROOT/systemd" ]]; then
  unit_dir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
  mkdir -p "$unit_dir"
  for unit in xiaojun-coordinator-backup.service xiaojun-coordinator-backup.timer; do
    ln -sfn "$ROOT/systemd/$unit" "$unit_dir/$unit"
    printf 'linked %s -> %s\n' "$unit_dir/$unit" "$ROOT/systemd/$unit"
  done
  systemctl --user daemon-reload >/dev/null 2>&1 || true
fi

echo "done"
