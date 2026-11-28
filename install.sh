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

for cli in .claude .codebuddy .grok; do
  for name in _xiaojun _mirror _watch _pm _lead _dev _tom _hw _ship; do
    file="$HOME/$cli/agents/$name.md"
    if [[ ! -f "$file" ]]; then
      echo "warning: missing agent entry: $file" >&2
    fi
  done
done

echo "done"
