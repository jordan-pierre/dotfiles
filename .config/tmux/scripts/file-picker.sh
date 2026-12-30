#!/usr/bin/env bash
# URL and file path picker for tmux, styled to match session-picker.sh. Runs
# inside a centered display-popup. It finds URLs and existing file paths in the
# visible text of the pane the popup was opened from, and lists them in screen
# order. Normal mode: j and k move, Tab marks, / filters. Enter opens marked
# URLs in the browser and copies marked files. o opens marked URLs in the
# browser and marked files in Neovim. y copies all marked items. r reveals
# marked files in Finder. q or Esc quits. In filter mode, letters type into the
# filter, Enter still acts, and Esc leaves filter mode. A toggles hidden items:
# directories and files with no extension, which are hidden by default.
# Usage: file-picker.sh PANE_ID PANE_CWD

set -euo pipefail

SCRIPT="$0"

URL_RE='https?://[^[:space:]>]*(:[0-9]+)?([/?][-a-zA-Z0-9@:%._+~#=]{0,})?/?'

# Absolute, ~/, and relative paths with a slash. Bash 3.2 compatible.
PATH_RE='(~/|/)[^][:space:]()<>{}"`|,;]+|[A-Za-z0-9._-]+(/[A-Za-z0-9._-]+)+'

ITEM_RE="$URL_RE|$PATH_RE"

# Print each URL and each existing file path in the pane's visible text once,
# in order. Each line is "kind<TAB>value", where kind is url, file, or hidden. Relative
# paths resolve against the pane's directory. Trailing punctuation is removed
# first, and :LINE suffixes are removed from file paths only. Lines that an agent
# TUI split at the pane edge are joined first (token-join.awk), so a URL or path
# split across two lines is matched whole.
find_items() {
  local pane="$1" cwd="$2" m p width base
  width=$(tmux display -p -t "$pane" '#{pane_width}')
  tmux capture-pane -p -J -t "$pane" |
    awk -v width="$width" -f "$(dirname "$SCRIPT")/token-join.awk" |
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
            base="${p##*/}"
            # A name has an extension when a dot follows its first character.
            if [[ -d "$p" || "${base#.}" != *.* ]]; then
              printf 'hidden\t%s\n' "$p"
            else
              printf 'file\t%s\n' "$p"
            fi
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

# Header text for the current kind and hidden-item state. No commas or
# parentheses, because fzf reads them as action syntax.
current_header() {
  local kind msg=""
  kind=$(cat "$PICKER_KIND")
  case "$kind" in
    url) msg="Showing url only. Press u again to show all" ;;
    file) msg="Showing file only. Press f again to show all" ;;
  esac
  if [[ -s "$PICKER_ALL" ]]; then
    if [[ -n "$msg" ]]; then
      msg="$msg. Hidden items shown"
    else
      msg="Hidden items shown. Press A to hide them"
    fi
  fi
  printf '%s' "$msg"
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
    files=$(items_of file "$@"; items_of hidden "$@")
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
    # Lines for the list. With a kind, only that kind: url or file. Hidden items
    # show only when A is on, and then the file kind includes them.
    show=0
    if [[ -s "$PICKER_ALL" ]]; then show=1; fi
    awk -F '\t' -v kind="${2:-}" -v show="$show" '
      $1 == "hidden" {
        if (show == 1 && (kind == "" || kind == "file")) print
        next
      }
      kind == "" || $1 == kind { print }
    ' "$PICKER_ITEMS"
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
        else
          printf '%s' "$kind" > "$PICKER_KIND"
        fi
        echo "reload($SCRIPT --list $(cat "$PICKER_KIND"))+change-header($(current_header))"
        ;;
      A)
        # A toggles hidden items: directories and files with no extension.
        if [[ -s "$PICKER_ALL" ]]; then
          : > "$PICKER_ALL"
        else
          printf '1' > "$PICKER_ALL"
        fi
        echo "reload($SCRIPT --list $(cat "$PICKER_KIND"))+change-header($(current_header))"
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
PICKER_ALL=$(mktemp)
export PICKER_ITEMS PICKER_KIND PICKER_ALL
trap 'rm -f "$PICKER_ITEMS" "$PICKER_KIND" "$PICKER_ALL"' EXIT
printf '%s\n' "$items" > "$PICKER_ITEMS"

binds=()
for key in j k / q o r y u f A esc; do
  binds+=(--bind "$key:transform($SCRIPT --key $key)")
done
binds+=(--bind "enter:become($SCRIPT --enter {+})")

# The newest item is the last line, so start there.
"$SCRIPT" --list |
  fzf --multi --disabled --reverse --prompt='> ' --pointer='>' --info=hidden --no-scrollbar --gutter=' ' \
    --border=rounded --border-label=' URLs and file paths ' --border-label-pos=top \
    --footer='enter open URLs, copy files   o open   y copy   r reveal   u URLs   f files   A hidden   / filter' \
    --tabstop=6 \
    --color='bg:-1,bg+:-1,fg:#cdd6f4,fg+:#ff5ea0,hl:#89b4fa,hl+:#ff5ea0,border:#5ea1ff,label:#5ea1ff:bold,prompt:#89b4fa,pointer:#ff5ea0' \
    --sync --bind 'start:last' \
    "${binds[@]}"
