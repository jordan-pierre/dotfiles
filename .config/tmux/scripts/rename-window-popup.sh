#!/usr/bin/env bash
# Rename the current window in a one-line centered popup, opened by prefix + ,.
# The line shows the window being renamed, then an editable name that starts
# as the current name. Enter renames the window, and Esc cancels.

set -euo pipefail

blue=$'\033[1;38;2;94;161;255m'
gray=$'\033[38;2;123;132;150m'
reset=$'\033[0m'

window=$(tmux display -p '#{window_id}')
index=$(tmux display -p '#{window_index}')
line=$(tmux display -p '#{window_name}')

printf '%sRename [%s] %s%s  %s>%s ' "$gray" "$index" "$line" "$reset" "$blue" "$reset"

while IFS= read -r -s -n 1 char; do
  case "$char" in
    $'\033')
      # A lone Esc cancels. Escape sequences such as arrow keys are skipped.
      sleep 0.05
      if ! IFS= read -r -s -n 1 -t 0 next; then
        exit 0
      fi
      if [[ "$next" == "[" || "$next" == "O" ]]; then
        IFS= read -r -s -n 1 _ || true
      fi
      ;;
    "")
      break
      ;;
    $'\177' | $'\b')
      if [[ -n "$line" ]]; then
        line="${line%?}"
        printf '\b \b'
      fi
      ;;
    *)
      line+="$char"
      printf '%s' "$char"
      ;;
  esac
done

if [[ -n "$line" ]]; then
  tmux rename-window -t "$window" "$line"
fi
