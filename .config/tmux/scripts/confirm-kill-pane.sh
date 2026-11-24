#!/usr/bin/env bash
# Centered y/n prompt before closing a pane. Runs inside a display-popup, which
# keeps the launching pane active, so tmux reports that pane as the target.

set -euo pipefail

pink=$'\033[1;38;2;255;94;160m'
yellow=$'\033[1;38;2;241;255;94m'
reset=$'\033[0m'

pane=$(tmux display -p '#{pane_id}')

printf '\n  %sClose pane?%s %s(y/n)%s ' "$pink" "$reset" "$yellow" "$reset"
read -r -n 1 answer || true
echo

if [[ "$answer" == "y" ]]; then
  tmux kill-pane -t "$pane"
fi
