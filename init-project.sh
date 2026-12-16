#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(git rev-parse --show-toplevel 2>/dev/null || pwd)"
STATE_DIR="$PROJECT_ROOT/.xiaojun"
PROJECT_NAME="$(basename "$PROJECT_ROOT")"

mkdir -p \
  "$STATE_DIR/artifacts/requirements" \
  "$STATE_DIR/artifacts/designs" \
  "$STATE_DIR/artifacts/implementations" \
  "$STATE_DIR/artifacts/reviews" \
  "$STATE_DIR/artifacts/research" \
  "$STATE_DIR/artifacts/alignment" \
  "$STATE_DIR/artifacts/daily" \
  "$STATE_DIR/artifacts/hardware" \
  "$STATE_DIR/artifacts/release" \
  "$STATE_DIR/checkpoints" \
  "$STATE_DIR/retrospectives" \
  "$STATE_DIR/memory/candidates"

init_file() {
  local template="$1"
  local target="$2"
  if [[ -e "$target" ]]; then
    echo "keep $target"
    return
  fi
  PROJECT_NAME="$PROJECT_NAME" perl -0pe 's/\Q<项目名>\E/$ENV{PROJECT_NAME}/g; s/\Q<仓库目录名>\E/$ENV{PROJECT_NAME}/g' "$template" > "$target"
  echo "create $target"
}

init_file "$ROOT/STATE.md" "$STATE_DIR/STATE.md"
init_file "$ROOT/templates/active-context.md" "$STATE_DIR/ACTIVE_CONTEXT.md"

for file in DECISIONS.jsonl MESSAGES.jsonl ALIGNMENT.jsonl LEDGER.jsonl CHECKPOINT_INDEX.jsonl SCOPE.jsonl; do
  if [[ ! -e "$STATE_DIR/$file" ]]; then
    : > "$STATE_DIR/$file"
    echo "create $STATE_DIR/$file"
  else
    echo "keep $STATE_DIR/$file"
  fi
done

for file in LESSONS.jsonl METRICS.jsonl XLEARN.jsonl; do
  if [[ ! -e "$STATE_DIR/memory/$file" ]]; then
    : > "$STATE_DIR/memory/$file"
    echo "create $STATE_DIR/memory/$file"
  else
    echo "keep $STATE_DIR/memory/$file"
  fi
done

if ! compgen -G "$STATE_DIR/checkpoints/CP-*.md" >/dev/null; then
  CHECKPOINT_ID="CP-$(date +%Y%m%d)-001"
  CHECKPOINT_PATH="checkpoints/$CHECKPOINT_ID.md"
  PROJECT_NAME="$PROJECT_NAME" CHECKPOINT_ID="$CHECKPOINT_ID" \
    perl -0pe 's/\Q<项目名>\E/$ENV{PROJECT_NAME}/g; s/CP-YYYYMMDD-NNN/$ENV{CHECKPOINT_ID}/g; s/(`state_version`:\s*)$/$1 1/m' \
    "$ROOT/templates/context-checkpoint.md" > "$STATE_DIR/$CHECKPOINT_PATH"
  printf '{"checkpoint_id":"%s","task_id":null,"state_version":1,"path":"%s","created_at":"%s","reason":"project_init","immutable":true}\n' \
    "$CHECKPOINT_ID" "$CHECKPOINT_PATH" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    >> "$STATE_DIR/CHECKPOINT_INDEX.jsonl"
  printf '%s\n' "$CHECKPOINT_PATH" > "$STATE_DIR/LATEST_CHECKPOINT"
  echo "create $STATE_DIR/$CHECKPOINT_PATH"
else
  echo "keep $STATE_DIR/checkpoints"
fi

if [[ ! -e "$STATE_DIR/LATEST_CHECKPOINT" ]]; then
  latest="$(find "$STATE_DIR/checkpoints" -name 'CP-*.md' -type f | sort | tail -1)"
  printf '%s\n' "${latest#"$STATE_DIR/"}" > "$STATE_DIR/LATEST_CHECKPOINT"
  echo "create $STATE_DIR/LATEST_CHECKPOINT"
fi

latest_rel="$(cat "$STATE_DIR/LATEST_CHECKPOINT")"
if [[ -z "$latest_rel" ]]; then
  echo "error: LATEST_CHECKPOINT is empty" >&2
  exit 1
fi
latest_id="$(basename "$latest_rel" .md)"
if grep -qE '^- `checkpoint_id`:[[:space:]]*$' "$STATE_DIR/ACTIVE_CONTEXT.md"; then
  CHECKPOINT_ID="$latest_id" CHECKPOINT_PATH="$latest_rel" \
    perl -0pi -e 's/(- `checkpoint_id`:\s*)$/$1 $ENV{CHECKPOINT_ID}/m; s/(- 文件：)`checkpoints\/`$/$1`$ENV{CHECKPOINT_PATH}`/m' \
    "$STATE_DIR/ACTIVE_CONTEXT.md"
fi

if [[ ! -e "$STATE_DIR/CONTEXT_CHECKPOINT.md" ]]; then
  {
    echo "# CONTEXT CHECKPOINT — $PROJECT_NAME"
    echo
    echo "> 兼容入口。不可变 checkpoint 位于 \`checkpoints/\`。"
    echo "> 当前最新：\`$(cat "$STATE_DIR/LATEST_CHECKPOINT")\`"
    echo "> 恢复时以 \`ACTIVE_CONTEXT.md\`、\`STATE.md\` 和最新 checkpoint 为准。"
  } > "$STATE_DIR/CONTEXT_CHECKPOINT.md"
  echo "create $STATE_DIR/CONTEXT_CHECKPOINT.md"
fi

echo "project state: $STATE_DIR"
