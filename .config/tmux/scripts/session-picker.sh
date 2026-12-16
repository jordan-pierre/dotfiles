#!/usr/bin/env bash
# Session picker for tmux, styled to match the nvim picker. Runs inside a
# centered display-popup. Normal mode: j and k move, n starts a new session
# named in the filter line (Enter creates, Esc cancels), / filters, , renames
# the highlighted session (Enter saves, Esc cancels), x or d asks to delete the
# highlighted session (y confirms, n cancels), q quits.
# Usage: session-picker.sh CURRENT_SESSION

set -euo pipefail

SCRIPT="$0"

# Window and pane tree for one session, in the status bar's colors.
pane_tree() {
  tmux list-panes -s -t "=$1" -F $'#{window_index}\t#{window_name}\t#{window_active}\t#{window_zoomed_flag}\t#{window_panes}\t#{pane_index}\t#{pane_active}\t#{pane_current_command}\t#{pane_current_path}' |
    awk -F '\t' '
      BEGIN {
        pink = "\033[1;38;2;255;94;160m"
        white = "\033[38;2;255;255;255m"
        yellow = "\033[38;2;241;255;94m"
        gray = "\033[38;2;123;132;150m"
        reset = "\033[0m"
        home = ENVIRON["HOME"]
      }
      {
        if ($1 != last) {
          last = $1
          color = ($3 == 1) ? pink : white
          zoom = ($4 == 1) ? " " yellow "(Z)" reset : ""
          plural = ($5 == 1) ? "" : "s"
          printf "%s[%s] %s%s%s  %s%s pane%s%s\n", color, $1, $2, reset, zoom, gray, $5, plural, reset
        }
        path = $9
        if (index(path, home) == 1) path = "~" substr(path, length(home) + 1)
        marker = ($7 == 1) ? pink ">" reset : " "
        printf "  %s %s%s%s  %s%s%s\n", marker, gray, $6, reset, yellow, $8, reset
        printf "      %s%s%s\n", gray, path, reset
      }'
}

list_sessions() {
  tmux list-sessions -F $'#{session_name}\t#{session_windows}' |
    awk -F '\t' '{ printf "%-20s %s windows\n", $1, $2 }'
}

case "${1:-}" in
  --list)
    list_sessions
    exit 0
    ;;
  --footer)
    # Bottom half of the left column: the tree, padded or cut to half the picker height.
    half=$(( ${FZF_LINES:-40} / 2 ))
    awk -v n="$half" '{ lines[NR] = $0 } END { for (i = 1; i <= n; i++) print (i <= NR ? lines[i] : "") }' <<< "$(pane_tree "$2")"
    exit 0
    ;;
  --preview)
    # Right column: the bottom of the session's active pane in its active window.
    tmux capture-pane -p -e -t "=$2:" | tail -n "${FZF_PREVIEW_LINES:-40}"
    exit 0
    ;;
  --key)
    # Each key asks this mode. Filter mode types the key; normal mode runs its command.
    key="$2"
    name="${3:-}"
    pending=$(cat "$PICKER_PENDING")
    if [[ "${FZF_INPUT_STATE:-}" == "enabled" ]]; then
      if [[ "$key" == "esc" && ( "$pending" == "create" || "$pending" == rename:* ) ]]; then
        : > "$PICKER_PENDING"
        echo "change-prompt(> )+change-header()+disable-search+change-query()"
      elif [[ "$key" == "esc" ]]; then
        echo disable-search
      else
        echo "put($key)"
      fi
      exit 0
    fi
    # A delete is waiting for y or n. Esc also cancels it.
    if [[ "$pending" == delete:* ]]; then
      case "$key" in
        y)
          : > "$PICKER_PENDING"
          tmux kill-session -t "=${pending#delete:}"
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
      n)
        printf 'create' > "$PICKER_PENDING"
        echo "change-prompt(New session: )+change-query()+enable-search+change-header(Type a name. Enter creates. Esc cancels)"
        ;;
      ,)
        printf 'rename:%s' "$name" > "$PICKER_PENDING"
        echo "change-prompt(Rename: )+change-query()+enable-search+change-header(Type a name. Enter renames. Esc cancels)"
        ;;
      x | d)
        if [[ "$name" == "${PICKER_CURRENT:-}" ]]; then
          echo "change-header(Switch away from this session before deleting it)"
        else
          printf 'delete:%s' "$name" > "$PICKER_PENDING"
          echo "change-header(Delete $name? y confirms, n cancels)"
        fi
        ;;
      *) echo ignore ;;
    esac
    exit 0
    ;;
  --enter)
    # Enter saves a pending rename or creates a pending session; otherwise it switches to the selection.
    pending=$(cat "$PICKER_PENDING")
    name="${2:-}"
    if [[ "$pending" == rename:* ]]; then
      old="${pending#rename:}"
      if [[ -n "$name" ]] && tmux rename-session -t "=$old" "$name" 2>/dev/null; then
        : > "$PICKER_PENDING"
        echo "reload($SCRIPT --list)+change-prompt(> )+change-header()+disable-search+change-query()"
      else
        echo "change-header(Name is empty or already used. Type another name or press Esc)"
      fi
      exit 0
    fi
    if [[ "$pending" != "create" ]]; then
      echo accept
      exit 0
    fi
    if [[ -n "$name" ]] && tmux new-session -d -s "$name" 2>/dev/null; then
      : > "$PICKER_PENDING"
      echo "reload($SCRIPT --list)+change-prompt(> )+change-header()+disable-search+change-query()"
    else
      echo "change-header(Name is empty or already used. Type another name or press Esc)"
    fi
    exit 0
    ;;
esac

export PICKER_CURRENT="${1:-}"
PICKER_PENDING=$(mktemp)
export PICKER_PENDING
trap 'rm -f "$PICKER_PENDING"' EXIT

binds=()
for key in j k q / n y esc; do
  binds+=(--bind "$key:transform($SCRIPT --key $key)")
done
for key in x d , ; do
  binds+=(--bind "$key:transform($SCRIPT --key $key {1})")
done
binds+=(--bind "enter:transform($SCRIPT --enter {q})")

selected=$(
  list_sessions |
    fzf --disabled --reverse --prompt='> ' --pointer='>' --info=hidden --no-scrollbar --gutter=' ' \
      --border=rounded --border-label=' Sessions ' --border-label-pos=top \
      --footer-border=line \
      --color='bg:-1,bg+:-1,fg:#cdd6f4,fg+:#ff5ea0,hl:#89b4fa,hl+:#ff5ea0,border:#5eff6c,label:#5eff6c:bold,prompt:#89b4fa,pointer:#ff5ea0' \
      "${binds[@]}" \
      --bind "focus:transform-footer($SCRIPT --footer {1})" \
      --preview="$SCRIPT --preview {1}" --preview-window='right:55%:border-left'
) || exit 0

tmux switch-client -t "=$(awk '{print $1}' <<< "$selected")"
