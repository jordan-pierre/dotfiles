#!/usr/bin/env bash
# URL and file path picker for tmux, styled to match session-picker.sh. Runs
# inside a centered display-popup. It finds URLs and existing file paths in the
# visible text of the pane the popup was opened from, and lists them in screen
# order. Normal mode: j and k move, Tab marks, / filters. Enter opens marked
# URLs in the browser and copies marked files. o opens marked URLs in the
# browser and marked files in Neovim. y copies all marked items. r reveals
# marked files in Finder. q or Esc quits. In filter mode, letters type into the
# filter, Enter still acts, and Esc leaves filter mode.
# Usage: file-picker.sh PANE_ID PANE_CWD

set -euo pipefail

SCRIPT="$0"

URL_RE='https?://[^[:space:]>]*(:[0-9]+)?([/?][-a-zA-Z0-9@:%._+~#=]{0,})?/?'

# Absolute, ~/, and relative paths with a slash. Bash 3.2 compatible.
PATH_RE='(~/|/)[^][:space:]()<>{}"`|,;]+|[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)+'

ITEM_RE="$URL_RE|$PATH_RE"

# Print each URL and each existing file path in the pane's visible text once,
# in order. Each line is "kind<TAB>value", where kind is url or file. Relative
# paths resolve against the pane's directory. Trailing punctuation is removed
# first, and :LINE suffixes are removed from file paths only.
find_items() {
  local pane="$1" cwd="$2" m p
  tmux capture-pane -p -J -t "$pane" |
    { grep -oE "$ITEM_RE" || true; } |
    while IFS= read -r m; do
      m=$(printf '%s' "$m" | sed -E 's/[.:!?]+$//')
      case "$m" in
        http://* | https://*)
          printf 'url\t%s\n' "$m"
          ;;
        *)
          p=$(printf '%s' "$m" | sed -E 's/:[0-9]+(:[0-9]+)?$//')
          case "$p" in
            "~/"*) p="$HOME/${p#"~/"}" ;;
            /*) ;;
            *) p="$cwd/$p" ;;
          esac
          if [[ -e "$p" ]]; then
            printf 'file\t%s\n' "$p"
          fi
          ;;
      esac
    done |
    awk '!seen[$0]++'
}

# Values of one kind, one per line. Items are "kind<TAB>value".
items_of() {
  local kind="$1" item
  shift
  for item in "$@"; do
    if [[ "$item" == "$kind"$'\t'* ]]; then
      printf '%s\n' "${item#*$'\t'}"
    fi
  done
  return 0
}

# Every value, one per line, in the order marked.
all_values() {
  local item
  for item in "$@"; do
    printf '%s\n' "${item#*$'\t'}"
  done
  return 0
}

# Each action reads values from stdin, one per line.
open_urls() {
  local u
  while IFS= read -r u; do
    open "$u"
  done
}

open_in_nvim() {
  local cmd="nvim -p --" dir="" p
  while IFS= read -r p; do
    if [[ -z "$dir" ]]; then
      dir=$(dirname -- "$p")
    fi
    cmd+=" $(printf '%q' "$p")"
  done
  tmux new-window -c "$dir" "$cmd"
}

reveal_files() {
  local f
  while IFS= read -r f; do
    open -R "$f"
  done
}

copy_values() {
  local values count
  values=$(cat)
  count=$(printf '%s\n' "$values" | wc -l | tr -d ' ')
  printf '%s\n' "$values" | pbcopy
  tmux display-message "Copied $count item(s)"
}

# Each action is called with the marked items. Nothing marked means nothing to do.
case "${1:-}" in
  --enter | --open | --copy | --reveal)
    action="$1"
    shift
    if (( $# == 0 )); then
      exit 0
    fi
    urls=$(items_of url "$@")
    files=$(items_of file "$@")
    case "$action" in
      --enter)
        if [[ -n "$urls" ]]; then printf '%s\n' "$urls" | open_urls; fi
        if [[ -n "$files" ]]; then printf '%s\n' "$files" | copy_values; fi
        ;;
      --open)
        if [[ -n "$urls" ]]; then printf '%s\n' "$urls" | open_urls; fi
        if [[ -n "$files" ]]; then printf '%s\n' "$files" | open_in_nvim; fi
        ;;
      --copy)
        all_values "$@" | copy_values
        ;;
      --reveal)
        if [[ -n "$files" ]]; then
          printf '%s\n' "$files" | reveal_files
        else
          tmux display-message "No file paths marked to reveal"
        fi
        ;;
    esac
    exit 0
    ;;
  --list)
    # Lines for the list. With a kind, only that kind: url or file.
    if [[ -z "${2:-}" ]]; then
      cat "$PICKER_ITEMS"
    else
      awk -F '\t' -v kind="$2" '$1 == kind' "$PICKER_ITEMS"
    fi
    exit 0
    ;;
  --key)
    # Each key asks this mode. Filter mode types the key. Normal mode runs its command.
    key="$2"
    if [[ "${FZF_INPUT_STATE:-}" == "enabled" ]]; then
      if [[ "$key" == "esc" ]]; then
        echo disable-search
      else
        echo "put($key)"
      fi
      exit 0
    fi
    case "$key" in
      j) echo down ;;
      k) echo up ;;
      /) echo enable-search ;;
      q | esc) echo abort ;;
      y) echo "become($SCRIPT --copy {+})" ;;
      o) echo "become($SCRIPT --open {+})" ;;
      r) echo "become($SCRIPT --reveal {+})" ;;
      u | f)
        # u shows only URLs and f only files. Pressing the same key again shows all.
        kind=url
        if [[ "$key" == f ]]; then kind=file; fi
        if [[ "$(cat "$PICKER_KIND")" == "$kind" ]]; then
          : > "$PICKER_KIND"
          echo "reload($SCRIPT --list)+change-header()"
        else
          printf '%s' "$kind" > "$PICKER_KIND"
          echo "reload($SCRIPT --list $kind)+change-header(Showing $kind only. Press $key again to show all)"
        fi
        ;;
      *) echo ignore ;;
    esac
    exit 0
    ;;
esac

# Inside a popup, tmux with no target reports the pane that was active before the popup opened.
PANE="${1:-$(tmux display -p '#{pane_id}')}"
CWD="${2:-$(tmux display -p '#{pane_current_path}')}"

items=$(find_items "$PANE" "$CWD")

if [[ -z "$items" ]]; then
  tmux display-message "No URLs or file paths on screen"
  exit 0
fi

PICKER_ITEMS=$(mktemp)
PICKER_KIND=$(mktemp)
export PICKER_ITEMS PICKER_KIND
trap 'rm -f "$PICKER_ITEMS" "$PICKER_KIND"' EXIT
printf '%s\n' "$items" > "$PICKER_ITEMS"

binds=()
for key in j k / q o r y u f esc; do
  binds+=(--bind "$key:transform($SCRIPT --key $key)")
done
binds+=(--bind "enter:become($SCRIPT --enter {+})")

# The newest item is the last line, so start there.
"$SCRIPT" --list |
  fzf --multi --disabled --reverse --prompt='> ' --pointer='>' --info=hidden --no-scrollbar --gutter=' ' \
    --border=rounded --border-label=' URLs and file paths ' --border-label-pos=top \
    --footer='enter open URLs, copy files   o open   y copy   r reveal   u URLs   f files   / filter' \
    --tabstop=6 \
    --color='bg:-1,bg+:-1,fg:#cdd6f4,fg+:#ff5ea0,hl:#89b4fa,hl+:#ff5ea0,border:#5ea1ff,label:#5ea1ff:bold,prompt:#89b4fa,pointer:#ff5ea0' \
    --sync --bind 'start:last' \
    "${binds[@]}"
