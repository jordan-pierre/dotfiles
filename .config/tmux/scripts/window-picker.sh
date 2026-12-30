#!/usr/bin/env bash
# Window picker for tmux, styled to match session-picker.sh. Runs inside a
# centered display-popup and lists the windows in the session the popup was
# opened from. The footer shows the panes of the highlighted window, and the
# right column previews its active pane. Normal mode: j and k move, / filters,
# Enter switches to the window, r or , renames it (Enter saves, Esc cancels),
# x or d asks to close it (y confirms, n cancels), q quits. The window the
# popup was opened from cannot be closed here.
# Usage: window-picker.sh (no arguments)

set -euo pipefail

SCRIPT="$0"

# One row per window: index, name, zoom flag, and pane count.
list_windows() {
  tmux list-windows -t "=$1" -F $'#{window_index}\t#{window_name}\t#{window_active}\t#{window_zoomed_flag}\t#{window_panes}' |
    awk -F '\t' '{
      zoom = ($4 == 1) ? " (Z)" : ""
      plural = ($5 == 1) ? "" : "s"
      printf "%-4s %s%s  %s pane%s\n", $1, $2, zoom, $5, plural
    }'
}

# Panes of one window, in the status bar's colors.
pane_list() {
  tmux list-panes -t "=$PICKER_SESSION:$1" -F $'#{pane_index}\t#{pane_active}\t#{pane_current_command}\t#{pane_current_path}' |
    awk -F '\t' '
      BEGIN {
        pink = "\033[1;38;2;255;94;160m"
        yellow = "\033[38;2;241;255;94m"
        gray = "\033[38;2;123;132;150m"
        reset = "\033[0m"
        home = ENVIRON["HOME"]
      }
      {
        path = $4
        if (index(path, home) == 1) path = "~" substr(path, length(home) + 1)
        marker = ($2 == 1) ? pink ">" reset : " "
        printf "  %s %s%s%s  %s%s%s  %s%s%s\n", marker, gray, $1, reset, yellow, $3, reset, gray, path, reset
      }'
}

case "${1:-}" in
  --list)
    list_windows "$PICKER_SESSION"
    exit 0
    ;;
  --footer)
    # Bottom half of the left column: the pane list, padded or cut to half the picker height.
    half=$(( ${FZF_LINES:-40} / 2 ))
    awk -v n="$half" '{ lines[NR] = $0 } END { for (i = 1; i <= n; i++) print (i <= NR ? lines[i] : "") }' <<< "$(pane_list "$2")"
    exit 0
    ;;
  --preview)
    # Right column: the bottom of the window's active pane.
    tmux capture-pane -p -e -t "=$PICKER_SESSION:$2" | tail -n "${FZF_PREVIEW_LINES:-40}"
    exit 0
    ;;
  --key)
    # Each key asks this mode. Filter and rename modes type the key. Normal mode runs its command.
    key="$2"
    idx="${3:-}"
    pending=$(cat "$PICKER_PENDING")
    if [[ "${FZF_INPUT_STATE:-}" == "enabled" ]]; then
      if [[ "$key" == "esc" && "$pending" == rename:* ]]; then
        : > "$PICKER_PENDING"
        echo "change-prompt(> )+change-header()+disable-search+change-query()"
      elif [[ "$key" == "esc" ]]; then
        echo disable-search
      else
        echo "put($key)"
      fi
      exit 0
    fi
    # A close is waiting for y or n. Esc also cancels it.
    if [[ "$pending" == delete:* ]]; then
      case "$key" in
        y)
          : > "$PICKER_PENDING"
          tmux kill-window -t "=$PICKER_SESSION:${pending#delete:}"
          echo "reload($SCRIPT --list)+change-header()"
          ;;
        n | esc)
          : > "$PICKER_PENDING"
          echo "change-header()"
          ;;
        j) echo down ;;
        k) echo up ;;
        *) echo ignore ;;
      esac
      exit 0
    fi
    case "$key" in
      j) echo down ;;
      k) echo up ;;
      /) echo enable-search ;;
      q) echo abort ;;
      r | ,)
        printf 'rename:%s' "$idx" > "$PICKER_PENDING"
        echo "change-prompt(Rename: )+change-query()+enable-search+change-header(Type a name. Enter renames. Esc cancels)"
        ;;
      x | d)
        if [[ "$idx" == "${PICKER_WINDOW:-}" ]]; then
          echo "change-header(Switch to another window before closing this one)"
        else
          printf 'delete:%s' "$idx" > "$PICKER_PENDING"
          echo "change-header(Close window $idx and its panes? y confirms, n cancels)"
        fi
        ;;
      *) echo ignore ;;
    esac
    exit 0
    ;;
  --enter)
    # Enter saves a pending rename; otherwise it switches to the selection.
    pending=$(cat "$PICKER_PENDING")
    if [[ "$pending" != rename:* ]]; then
      echo accept
      exit 0
    fi
    idx="${pending#rename:}"
    name="${2:-}"
    if [[ -n "$name" ]] && tmux rename-window -t "=$PICKER_SESSION:$idx" "$name"; then
      : > "$PICKER_PENDING"
      echo "reload($SCRIPT --list)+change-prompt(> )+change-header()+disable-search+change-query()"
    else
      echo "change-header(Name is empty or rename failed. Type another name or press Esc)"
    fi
    exit 0
    ;;
esac

PICKER_SESSION=$(tmux display -p '#{session_name}')
PICKER_WINDOW=$(tmux display -p '#{window_index}')
export PICKER_SESSION PICKER_WINDOW
PICKER_PENDING=$(mktemp)
export PICKER_PENDING
trap 'rm -f "$PICKER_PENDING"' EXIT

binds=()
for key in j k q / esc y n; do
  binds+=(--bind "$key:transform($SCRIPT --key $key)")
done
for key in r , x d; do
  binds+=(--bind "$key:transform($SCRIPT --key $key {1})")
done
binds+=(--bind "enter:transform($SCRIPT --enter {q})")

selected=$(
  list_windows "$PICKER_SESSION" |
    fzf --disabled --reverse --prompt='> ' --pointer='>' --info=hidden --no-scrollbar --gutter=' ' \
      --border=rounded --border-label=' Windows ' --border-label-pos=top \
      --footer-border=line \
      --color='bg:-1,bg+:-1,fg:#cdd6f4,fg+:#ff5ea0,hl:#89b4fa,hl+:#ff5ea0,border:#ff5ea0,label:#ff5ea0:bold,prompt:#89b4fa,pointer:#ff5ea0' \
      "${binds[@]}" \
      --bind "focus:transform-footer($SCRIPT --footer {1})" \
      --preview="$SCRIPT --preview {1}" --preview-window='right:55%:border-left'
) || exit 0

tmux select-window -t "=$PICKER_SESSION:$(awk '{print $1}' <<< "$selected")"
