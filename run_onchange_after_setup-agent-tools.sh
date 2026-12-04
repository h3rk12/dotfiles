#!/bin/sh
# Hooks Rex and Cua Driver (casks in dot_Brewfile) into Claude Code and Codex.
# Their skills and hooks come from the apps themselves, so they stay out of .chezmoidata.yaml.
set -eu

bin_dir="$HOME/.local/bin"
mkdir -p "$bin_dir"

# The casks do not put either CLI on PATH under ~/.local/bin; link them like the apps' own installers do.
link_cli() {
  [ -x "$2" ] || return 1
  [ -e "$bin_dir/$1" ] || ln -s "$2" "$bin_dir/$1"
}

if link_cli rex "/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"; then
  "$bin_dir/rex" skill setup --agent claude --agent codex
else
  echo "Rex.app not found; run brew bundle first." >&2
fi

if link_cli cua-driver /Applications/CuaDriver.app/Contents/MacOS/cua-driver; then
  "$bin_dir/cua-driver" skills install
else
  echo "CuaDriver.app not found; run brew bundle first." >&2
fi
