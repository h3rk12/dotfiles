#!/bin/sh
set -eu

source_dir="$HOME/.agents/skills"
target_dir="$HOME/.claude/skills"

[ -d "$source_dir" ] || exit 0
mkdir -p "$target_dir"

for skill_dir in "$source_dir"/*; do
  [ -d "$skill_dir" ] || continue
  skill_name=${skill_dir##*/}
  target="$target_dir/$skill_name"

  if [ ! -e "$target" ] && [ ! -L "$target" ]; then
    ln -s "../../.agents/skills/$skill_name" "$target"
  fi
done
