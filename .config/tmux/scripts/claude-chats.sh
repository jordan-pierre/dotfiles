#!/usr/bin/env bash
# Claude chat status for tmux: the status-bar count, the unread and all-chats popups,
# and the closed-chat history. Chat state comes from ~/.claude/chats, written by
# claude-chat-state.sh.
# Usage (called by tmux and by fzf; see the bindings in tmux.conf):
#   claude-chats.sh --count              status-bar text: [!] ready / total
#   claude-chats.sh --unread             unread popup (prefix + i)
#   claude-chats.sh --all                all-chats popup (prefix + h)
#   claude-chats.sh --list MODE          rows for fzf: ALL, UNREAD, or CLOSED
#   claude-chats.sh --preview PANE SID   right column
#   claude-chats.sh --key KEY SID        key handler inside the popups
#   claude-chats.sh --toggle-closed      flip between live and closed chats
#   claude-chats.sh --toggle-scope       flip between all sessions and this session
#   claude-chats.sh --mark-focused       mark the focused finished chats as read
# Written for macOS bash 3.2.

root="$HOME/.claude/chats"
live="$root/live"
closed="$root/closed"
mkdir -p "$live" "$closed"

SCRIPT="$(cd "$(dirname "$0")" && pwd)/$(basename "$0")"
TAB="$(printf '\t')"
# Working: the spinner line ("✻ Billowing… (7m 3s · ↓ 67.4k tokens)"). The glyph rotates, so match the
# ellipsis and "tokens". "esc to interrupt" covers the older footer.
WORKING_PATTERN='esc to interrupt|….*tokens'
CLOSED_KEEP_DAYS=30
now="$(date +%s)"

# Colors match tmux.conf and the pickers.
ORANGE=$'\033[38;2;255;190;94m'
YELLOW=$'\033[38;2;241;255;94m'
GREEN=$'\033[38;2;94;255;108m'
MAGENTA=$'\033[38;2;255;94;160m'
BLUE=$'\033[38;2;94;161;255m'
GRAY=$'\033[38;2;123;132;150m'
RESET=$'\033[0m'

claude_ttys() {
  ps -Ao tty,command 2>/dev/null | awk '
    $1 != "??" { n = split($2, p, "/"); if (p[n] == "claude") print $1 }
  ' | sort -u
}

# One line per tmux pane that runs Claude Code: pane|session|window name|path.
claude_panes() {
  local ttys pid ptty sess wname path
  ttys="$(claude_ttys)"
  [ -n "$ttys" ] || return 0
  tmux list-panes -a -F '#{pane_id}|#{pane_tty}|#{session_name}|#{window_name}|#{pane_current_path}' 2>/dev/null |
    while IFS='|' read -r pid ptty sess wname path; do
      if printf '%s\n' "$ttys" | grep -qxF "${ptty#/dev/}"; then
        printf '%s|%s|%s|%s\n' "$pid" "$sess" "$wname" "$path"
      fi
    done
}

# True when the window was renamed by hand, which turns off automatic-rename.
window_renamed() {
  [ "$(tmux show-options -wqv -t "$1" automatic-rename 2>/dev/null)" = off ]
}

# True when Claude is processing: the spinner or footer sits in the pane's bottom lines.
pane_working() {
  tmux capture-pane -p -t "$1" 2>/dev/null | awk 'NF' | tail -n 8 | grep -qE "$WORKING_PATTERN"
}

# Prints sid|state|epoch|cwd|label for the live record on a pane, if any.
record_for_pane() {
  local f st ep pn cw lb
  for f in "$live"/*; do
    [ -f "$f" ] || continue
    IFS='|' read -r st ep pn cw lb < "$f"
    if [ "$pn" = "$1" ]; then
      printf '%s|%s|%s|%s|%s\n' "$(basename "$f")" "$st" "$ep" "$cw" "$lb"
      return 0
    fi
  done
  return 0
}

tildify() {
  case "$1" in
    "$HOME"*) printf '~%s' "${1#"$HOME"}" ;;
    *) printf '%s' "$1" ;;
  esac
}

ago() {  # seconds -> "5m ago"
  local s="$1"
  if [ "$s" -lt 3600 ]; then echo "$((s / 60))m ago"
  elif [ "$s" -lt 86400 ]; then echo "$((s / 3600))h ago"
  else echo "$((s / 86400))d ago"
  fi
}

# Moves chats whose pane has gone (or that have no pane) into closed/, and drops old closed records.
sweep() {
  local alive f st ep pn cw lb sid
  alive=" $(claude_panes | cut -d'|' -f1 | tr '\n' ' ') "
  for f in "$live"/*; do
    [ -f "$f" ] || continue
    IFS='|' read -r st ep pn cw lb < "$f"
    if [ -n "$pn" ]; then
      case "$alive" in *" $pn "*) continue ;; esac
    fi
    sid="$(basename "$f")"
    printf '%s|%s|%s||%s\n' "$now" "$cw" "$lb" "$pn" > "$closed/$sid"
    rm -f "$f" "$live/.viewed-$sid"
  done
  find "$closed" -type f -mtime +"$CLOSED_KEEP_DAYS" -delete 2>/dev/null
  return 0
}

# Live rows: group|session|label|sid|pane|display|epoch, one per Claude pane.
# Groups: 1 waiting, 2 unread, 3 working, 4 read or idle. Epoch (field 7) is the last state change.
live_rows() {
  local pid sess wname path rec sid st ep cw lb grp name color label disp
  mark_focused
  claude_panes | while IFS='|' read -r pid sess wname path; do
    rec="$(record_for_pane "$pid")"
    IFS='|' read -r sid st ep cw lb <<< "$rec"
    if pane_working "$pid"; then
      grp=3; name="WORKING"; color="$BLUE"
    elif [ "$st" = permission ]; then
      grp=1; name="WAITING"; color="$YELLOW"
    elif [ "$st" = done ] && [ ! -f "$live/.viewed-$sid" ]; then
      grp=2; name="UNREAD"; color="$GREEN"
    elif [ "$st" = done ]; then
      grp=4; name="READ"; color="$GRAY"
    else
      grp=4; name="IDLE"; color="$GRAY"
    fi
    if window_renamed "$pid"; then label="$wname"; lcolor="$MAGENTA"; else label="$lb"; lcolor="$ORANGE"; fi
    [ -n "$label" ] || label="$(basename "$path")"
    disp="${color}${name}${RESET}  ${GREEN}${sess}${RESET}  ${lcolor}${label}${RESET}  ${GRAY}$(tildify "$path")${RESET}"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$grp" "$sess" "$label" "$sid" "$pid" "$disp" "$ep"
  done
}

# Closed rows: 5|session|label|sid||display|ended.
closed_rows() {
  local f ended cw lb sess pn sid label age disp
  for f in "$closed"/*; do
    [ -f "$f" ] || continue
    IFS='|' read -r ended cw lb sess pn < "$f"
    sid="$(basename "$f")"
    label="$lb"; [ -n "$label" ] || label="$(basename "$cw")"
    [ -n "$sess" ] || sess="-"
    age=$(( now - ended ))
    disp="${GRAY}CLOSED${RESET}  ${GREEN}${sess}${RESET}  ${ORANGE}${label}${RESET}  ${GRAY}$(tildify "$cw")  $(ago "$age")${RESET}"
    printf '5\t%s\t%s\t%s\t\t%s\t%s\n' "$sess" "$label" "$sid" "$disp" "$ended"
  done
}

# Applies the scope filter: "session" keeps rows from the session the popup opened in.
scope_filter() {
  if [ "$(cat "${PICKER_SCOPE_FILE:-/dev/null}" 2>/dev/null)" = session ]; then
    awk -F'\t' -v s="${PICKER_OPEN_SESSION:-}" '$2 == s'
  else
    cat
  fi
}

list() {  # ALL | UNREAD | CLOSED
  sweep
  case "$1" in
    UNREAD) live_rows | awk -F'\t' '$1 <= 2' | scope_filter | sort -t"$TAB" -k1,1n -k7,7nr ;;
    CLOSED) closed_rows | scope_filter | sort -t"$TAB" -k7,7nr ;;
    *) live_rows | scope_filter | sort -t"$TAB" -k1,1n -k7,7nr ;;
  esac
}

preview() {  # pane sid
  local ended cw lb sess
  if [ -n "$1" ] && tmux display -p -t "$1" '#{pane_id}' >/dev/null 2>&1; then
    tmux capture-pane -pe -J -t "$1" | tail -n "${FZF_PREVIEW_LINES:-40}"
  elif [ -f "$closed/$2" ]; then
    IFS='|' read -r ended cw lb sess _ < "$closed/$2"
    printf 'Chat id  %s\nTitle    %s\nPath     %s\nSession  %s\nEnded    %s\n' \
      "$2" "$lb" "$cw" "${sess:--}" "$(date -r "$ended" '+%Y-%m-%d %H:%M')"
  fi
}

copy() {  # sid -> clipboard; prints an fzf action for the header
  if [ -z "$1" ]; then
    echo "change-header(No chat id for this chat)"
    return 0
  fi
  printf '%s' "$1" | pbcopy
  echo "change-header(Copied chat id $1)"
}

toggle_closed() {
  local next label
  if [ "$(cat "$PICKER_MODE_FILE")" = CLOSED ]; then next=ALL; label="Chats"; else next=CLOSED; label="Closed chats"; fi
  printf '%s' "$next" > "$PICKER_MODE_FILE"
  echo "reload($SCRIPT --list $next)+change-border-label( $label )"
}

toggle_scope() {
  local next label
  if [ "$(cat "$PICKER_SCOPE_FILE")" = session ]; then next=all; label="all sessions"; else next=session; label="session ${PICKER_OPEN_SESSION}"; fi
  printf '%s' "$next" > "$PICKER_SCOPE_FILE"
  echo "reload($SCRIPT --list $(cat "$PICKER_MODE_FILE"))+change-header(Showing $label)"
}

# Key handler. Filter-typing mode passes keys through, the same way window-picker.sh does.
key() {  # key sid
  local k="$1" sid="$2"
  if [ "${FZF_INPUT_STATE:-}" = enabled ]; then
    case "$k" in
      esc) echo disable-search ;;
      tab) echo ignore ;;
      *) echo "put($k)" ;;
    esac
    return 0
  fi
  case "$k" in
    j) echo down ;;
    k) echo up ;;
    /) echo enable-search ;;
    q | esc) echo abort ;;
    y) copy "$sid" ;;
    s) toggle_scope ;;
    tab)
      if [ "${PICKER_CLOSED_TOGGLE:-no}" = yes ]; then toggle_closed; else echo ignore; fi ;;
    *) echo ignore ;;
  esac
}

jump() {  # pane sid: switch to a live chat's pane and mark it read
  local pane="$1" sid="$2" sess
  [ -n "$sid" ] && touch "$live/.viewed-$sid"
  sess="$(tmux display -p -t "$pane" '#{session_name}' 2>/dev/null)"
  [ -n "$sess" ] || return 0
  tmux switch-client -t "=$sess" \; select-window -t "$pane" \; select-pane -t "$pane"
}

restore() {  # sid: pick or create a session, then resume the chat there in a new window
  local sid="$1" ended cwd lb sess pn out query sel name pane
  [ -f "$closed/$sid" ] || return 0
  IFS='|' read -r ended cwd lb sess pn < "$closed/$sid"
  [ -d "$cwd" ] || cwd="$HOME"
  out="$(tmux list-sessions -F '#{session_name}' 2>/dev/null |
    fzf --print-query --reverse --prompt='Restore in session > ' \
        --header='Pick a session, or type a new name to create one. Esc cancels.' \
        --border=rounded --color='border:#ffbe5e,prompt:#ffbe5e,header:#ffbe5e')" || true
  [ -n "$out" ] || return 0
  query="$(printf '%s\n' "$out" | sed -n 1p)"
  sel="$(printf '%s\n' "$out" | sed -n 2p)"
  name="${sel:-$query}"
  [ -n "$name" ] || return 0
  tmux has-session -t "=$name" 2>/dev/null || tmux new-session -d -s "$name" -c "$cwd"
  pane="$(tmux new-window -d -P -F '#{pane_id}' -t "=$name:" -c "$cwd")"
  tmux send-keys -t "$pane" "claude --resume $sid" Enter
  rm -f "$closed/$sid"
  tmux switch-client -t "=$name" \; select-window -t "$pane"
}

count() {
  local all total ready
  sweep
  all="$(live_rows)"
  total="$(printf '%s\n' "$all" | grep -c .)"
  ready="$(printf '%s\n' "$all" | awk -F'\t' '$1 <= 2' | grep -c .)"
  # Nothing to show when no chat needs attention.
  [ "${ready:-0}" -gt 0 ] || return 0
  printf '  #[fg=#ffbe5e,bold][!] %s/%s#[default]' "$ready" "${total:-0}"
}

# Panes you are looking at: the active pane of each attached session's active window,
# counted only while a client has terminal focus.
viewing_panes() {
  tmux list-clients -F '#{client_flags}' 2>/dev/null | grep -q focused || return 0
  tmux list-panes -a -f '#{&&:#{pane_active},#{&&:#{window_active},#{session_attached}}}' -F '#{pane_id}' 2>/dev/null
}

# Marks finished chats as read when you are looking at their pane.
mark_focused() {
  local focused f st pn
  focused=" $(viewing_panes | tr '\n' ' ') "
  for f in "$live"/*; do
    [ -f "$f" ] || continue
    IFS='|' read -r st _ pn _ _ < "$f"
    case "$focused" in *" $pn "*) ;; *) continue ;; esac
    [ "$st" = done ] && touch "$live/.viewed-$(basename "$f")"
  done
  return 0
}

run_picker() {  # title list-mode closed-toggle-allowed
  local title="$1" mode="$2" selected grp sid pane binds=()
  PICKER_MODE_FILE="$(mktemp)"; PICKER_SCOPE_FILE="$(mktemp)"
  export PICKER_MODE_FILE PICKER_SCOPE_FILE
  export PICKER_OPEN_SESSION="$(tmux display -p '#{session_name}')"
  export PICKER_CLOSED_TOGGLE="$3"
  printf '%s' "$mode" > "$PICKER_MODE_FILE"
  printf 'all' > "$PICKER_SCOPE_FILE"
  trap 'rm -f "$PICKER_MODE_FILE" "$PICKER_SCOPE_FILE"' EXIT

  for k in j k q / esc s tab; do
    binds+=(--bind "$k:transform($SCRIPT --key $k {4})")
  done
  binds+=(--bind "y:transform($SCRIPT --key y {4})")

  selected="$(
    list "$mode" |
      fzf --ansi --disabled --no-sort --reverse --delimiter="$TAB" --with-nth=6 \
          --prompt='> ' --pointer='>' --info=hidden --no-scrollbar --gutter=' ' \
          --border=rounded --border-label=" $title " --border-label-pos=top \
          --footer='Enter open · y copy id · s this session · Tab closed · q quit' --footer-border=line \
          --color='bg:-1,bg+:-1,fg:#cdd6f4,fg+:#ffbe5e,hl:#89b4fa,hl+:#ffbe5e,border:#ffbe5e,label:#ffbe5e:bold,prompt:#ffbe5e,pointer:#ffbe5e' \
          --preview="$SCRIPT --preview {5} {4}" --preview-window='right:55%:border-left' \
          "${binds[@]}"
  )" || exit 0

  grp="$(printf '%s' "$selected" | cut -f1)"
  sid="$(printf '%s' "$selected" | cut -f4)"
  pane="$(printf '%s' "$selected" | cut -f5)"
  if [ "$grp" = 5 ]; then
    restore "$sid"
  else
    jump "$pane" "$sid"
  fi
}

case "${1:-}" in
  --count) count ;;
  --list) list "${2:-ALL}" ;;
  --preview) preview "${2:-}" "${3:-}" ;;
  --key) key "${2:-}" "${3:-}" ;;
  --toggle-closed) toggle_closed ;;
  --toggle-scope) toggle_scope ;;
  --mark-focused) mark_focused ;;
  --unread) run_picker "Unread chats" UNREAD no ;;
  --all) run_picker "Chats" ALL yes ;;
  *)
    echo "usage: claude-chats.sh --count | --unread | --all | --list MODE | --preview PANE SID | --mark-focused" >&2
    exit 1
    ;;
esac
