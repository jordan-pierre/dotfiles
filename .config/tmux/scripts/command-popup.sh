#!/usr/bin/env bash
# Command line for tmux in a centered popup, opened by prefix + :.
# Enter runs the typed command as a tmux command. Esc closes the popup.

set -euo pipefail

blue=$'\033[1;38;2;94;161;255m'
reset=$'\033[0m'

line=""
printf '%s:%s ' "$blue" "$reset"

while IFS= read -r -s -n 1 char; do
  case "$char" in
    $'\033')
      # A lone Esc closes the popup. Escape sequences such as arrow keys are skipped.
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

if [[ -z "$line" ]]; then
  exit 0
fi

read -r -a words <<< "$line"
tmux "${words[@]}"
