#!/usr/bin/env bash
# Agent chat status for tmux: the status-bar count, the unread and all-chats popups,
# and the closed-chat history. Covers Claude Code and pi. Chat state comes from
# ~/.agents/chats/<agent>/, written by ~/.claude/hooks/agent-chat-state.sh.
# Usage (called by tmux and by fzf; see the bindings in tmux.conf):
#   agent-chats.sh --count              status-bar text: [!] ready / total
#   agent-chats.sh --unread             unread popup (prefix + i)
#   agent-chats.sh --all                all-chats popup (prefix + h)
#   agent-chats.sh --list MODE          rows for fzf: ALL, UNREAD, or CLOSED
#   agent-chats.sh --preview PANE SID AGENT   right column
#   agent-chats.sh --key KEY SID        key handler inside the popups
#   agent-chats.sh --toggle-closed      flip between live and closed chats
#   agent-chats.sh --toggle-scope       flip between all sessions and this session
#   agent-chats.sh --toggle-agent AGENT flip the agent filter (claude or pi; again clears it)
#   agent-chats.sh --mark-focused       mark the focused finished chats as read
#   agent-chats.sh --search QUERY       rows matching QUERY (title or body, per the picker's search mode)
#   agent-chats.sh --refresh            rows for the current query, after a filter toggle
# Keys in the popups: C shows Claude chats, P shows pi chats. / searches titles, ? searches prompt bodies.
# Body search reads your prompts only, cached under $AGENT_CHAT_CACHE_DIR (default ~/.cache/agent-chats).
# Written for macOS bash 3.2.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/agent-lib.sh"

SCRIPT="$SCRIPT_DIR/$(basename "$0")"
TAB="$(printf '\t')"
# Working: the spinner line ("✻ Billowing… (7m 3s · ↓ 67.4k tokens)"). The glyph rotates, so match the
# ellipsis and "tokens". "esc to interrupt" covers the older footer. Chats in the running state
# (written by the hook) also count as working.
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

# One line per tmux pane that runs an agent: pane|session|window name|path|agent.
agent_panes() {
  local ttys pid ptty sess wname path tty agent
  ttys="$(agent_ttys)"
  [ -n "$ttys" ] || return 0
  tmux list-panes -a -F '#{pane_id}|#{pane_tty}|#{session_name}|#{window_name}|#{pane_current_path}' 2>/dev/null |
    while IFS='|' read -r pid ptty sess wname path; do
      tty="$(printf '%s\n' "$ttys" | awk -v t="${ptty#/dev/}" '$1 == t { print $2; exit }')"
      if [ -n "$tty" ]; then
        printf '%s|%s|%s|%s|%s\n' "$pid" "$sess" "$wname" "$path" "$tty"
      fi
    done
}

# True when the window was renamed by hand, which turns off automatic-rename.
window_renamed() {
  [ "$(tmux show-options -wqv -t "$1" automatic-rename 2>/dev/null)" = off ]
}

# True when the agent is processing: the spinner or footer sits in the pane's bottom lines.
pane_working() {
  tmux capture-pane -p -t "$1" 2>/dev/null | awk 'NF' | tail -n 8 | grep -qE "$WORKING_PATTERN"
}

# Prints sid|state|epoch|cwd|label|agent for the live record on a pane, if any. Searches every agent.
record_for_pane() {
  local agent f st ep pn cw lb
  for agent in $AGENTS; do
    for f in "$(agent_live_dir "$agent")"/*; do
      [ -f "$f" ] || continue
      IFS='|' read -r st ep pn cw lb < "$f"
      if [ "$pn" = "$1" ]; then
        printf '%s|%s|%s|%s|%s|%s\n' "$(basename "$f")" "$st" "$ep" "$cw" "$lb" "$agent"
        return 0
      fi
    done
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
  local alive agent f st ep pn cw lb sid live closed
  alive=" $(agent_panes | cut -d'|' -f1 | tr '\n' ' ') "
  for agent in $AGENTS; do
    live="$(agent_live_dir "$agent")"; closed="$(agent_closed_dir "$agent")"
    mkdir -p "$live" "$closed"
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
  done
  return 0
}

# Live rows: group|session|label|sid|pane|display|epoch|agent, one per agent pane.
# Groups: 1 waiting, 2 unread, 3 working, 4 read or idle. Epoch (field 7) is the last state change.
live_rows() {
  local pid sess wname path agent rec sid st ep cw lb grp name color label disp lcolor tag
  mark_focused
  agent_panes | while IFS='|' read -r pid sess wname path agent; do
    rec="$(record_for_pane "$pid")"
    IFS='|' read -r sid st ep cw lb _ <<< "$rec"
    local live; live="$(agent_live_dir "$agent")"
    if pane_working "$pid" || [ "$st" = running ]; then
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
    tag="$(agent_tag "$agent")"
    disp="${color}$(printf '%-7s' "$name")${RESET} ${tag}  ${GREEN}${sess}${RESET}  ${lcolor}${label}${RESET}  ${GRAY}$(tildify "$path")${RESET}"
    printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$grp" "$sess" "$label" "$sid" "$pid" "$disp" "$ep" "$agent"
  done
}

agent_tag() {  # agent -> short colored tag
  case "$1" in
    claude) printf '%s[C]%s' "$ORANGE" "$RESET" ;;
    pi) printf '%s[P]%s' "$MAGENTA" "$RESET" ;;
  esac
}

# Closed rows: 5|session|label|sid||display|ended|agent.
closed_rows() {
  local agent f ended cw lb sess pn sid label age disp closed
  for agent in $AGENTS; do
    closed="$(agent_closed_dir "$agent")"
    for f in "$closed"/*; do
      [ -f "$f" ] || continue
      IFS='|' read -r ended cw lb sess pn < "$f"
      sid="$(basename "$f")"
      label="$lb"; [ -n "$label" ] || label="$(basename "$cw")"
      [ -n "$sess" ] || sess="-"
      age=$(( now - ended ))
      disp="${GRAY}$(printf '%-7s' CLOSED)${RESET} $(agent_tag "$agent")  ${GREEN}${sess}${RESET}  ${ORANGE}${label}${RESET}  ${GRAY}$(tildify "$cw")  $(ago "$age")${RESET}"
      printf '5\t%s\t%s\t%s\t\t%s\t%s\t%s\n' "$sess" "$label" "$sid" "$disp" "$ended" "$agent"
    done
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

# Applies the agent filter: "claude" or "pi" keeps that agent's rows. "all" keeps everything.
agent_filter() {
  local want
  want="$(cat "${PICKER_AGENT_FILE:-/dev/null}" 2>/dev/null)"
  case "$want" in
    claude|pi) awk -F'\t' -v a="$want" '$8 == a' ;;
    *) cat ;;
  esac
}

list() {  # ALL | UNREAD | CLOSED
  sweep
  case "$1" in
    UNREAD) live_rows | awk -F'\t' '$1 <= 2' | scope_filter | agent_filter | sort -t"$TAB" -k1,1n -k7,7nr ;;
    CLOSED) closed_rows | scope_filter | agent_filter | sort -t"$TAB" -k7,7nr ;;
    *) live_rows | scope_filter | agent_filter | sort -t"$TAB" -k1,1n -k7,7nr ;;
  esac
}

preview() {  # pane sid agent
  local ended cw lb sess agent="$3" summary
  summary="$(cat "$CACHE_ROOT/$3/$2.summary" 2>/dev/null)"
  [ -n "$summary" ] && printf 'Summary  %s\n\n' "$summary"
  if [ -n "$1" ] && tmux display -p -t "$1" '#{pane_id}' >/dev/null 2>&1; then
    tmux capture-pane -pe -J -t "$1" | tail -n "${FZF_PREVIEW_LINES:-40}"
  elif [ -f "$(agent_closed_dir "$agent")/$2" ]; then
    IFS='|' read -r ended cw lb sess _ < "$(agent_closed_dir "$agent")/$2"
    printf 'Agent    %s\nChat id  %s\nTitle    %s\nPath     %s\nSession  %s\nEnded    %s\n' \
      "$agent" "$2" "$lb" "$cw" "${sess:--}" "$(date -r "$ended" '+%Y-%m-%d %H:%M')"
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
  echo "reload($SCRIPT --refresh)+change-border-label( $label )"
}

toggle_scope() {
  local next label
  if [ "$(cat "$PICKER_SCOPE_FILE")" = session ]; then next=all; label="all sessions"; else next=session; label="session ${PICKER_OPEN_SESSION}"; fi
  printf '%s' "$next" > "$PICKER_SCOPE_FILE"
  echo "reload($SCRIPT --refresh)+change-header(Showing $label)"
}

# Agent filter: pressing the key for the active agent clears the filter.
toggle_agent() {  # claude | pi
  local cur next label
  cur="$(cat "$PICKER_AGENT_FILE")"
  if [ "$cur" = "$1" ]; then next=all; label="all agents"; else next="$1"; label="$1 only"; fi
  printf '%s' "$next" > "$PICKER_AGENT_FILE"
  echo "reload($SCRIPT --refresh)+change-header(Showing $label)"
}

# Key handler. Filter-typing mode passes keys through, the same way window-picker.sh does.
key() {  # key sid
  local k="$1" sid="$2"
  if [ "${FZF_INPUT_STATE:-}" = enabled ]; then
    case "$k" in
      esc) echo "disable-search+clear-query+change-prompt(> )+reload($SCRIPT --search)" ;;
      tab) echo ignore ;;
      *) echo "put($k)" ;;
    esac
    return 0
  fi
  case "$k" in
    j) echo down ;;
    k) echo up ;;
    /) printf title > "$PICKER_SEARCH_FILE"; echo "enable-search+change-prompt(/ )+change-header(Search titles · esc clears)" ;;
    '?') printf body > "$PICKER_SEARCH_FILE"; echo "enable-search+change-prompt(? )+change-header(Search prompt bodies · esc clears)" ;;
    q | esc) echo abort ;;
    y) copy "$sid" ;;
    s) toggle_scope ;;
    C) toggle_agent claude ;;
    P) toggle_agent pi ;;
    tab)
      if [ "${PICKER_CLOSED_TOGGLE:-no}" = yes ]; then toggle_closed; else echo ignore; fi ;;
    *) echo ignore ;;
  esac
}

jump() {  # pane sid agent: switch to a live chat's pane and mark it read
  local pane="$1" sid="$2" agent="$3" sess
  [ -n "$sid" ] && [ -n "$agent" ] && touch "$(agent_live_dir "$agent")/.viewed-$sid"
  sess="$(tmux display -p -t "$pane" '#{session_name}' 2>/dev/null)"
  [ -n "$sess" ] || return 0
  tmux switch-client -t "=$sess" \; select-window -t "$pane" \; select-pane -t "$pane"
}

restore() {  # sid agent: pick or create a session, then resume the chat there in a new window
  local sid="$1" agent="$2" closed ended cwd lb sess pn out query sel name pane cmd
  closed="$(agent_closed_dir "$agent")/$sid"
  [ -f "$closed" ] || return 0
  IFS='|' read -r ended cwd lb sess pn < "$closed"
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
  cmd="$(agent_resume_command "$agent" "$sid")" || return 0
  tmux has-session -t "=$name" 2>/dev/null || tmux new-session -d -s "$name" -c "$cwd"
  pane="$(tmux new-window -d -P -F '#{pane_id}' -t "=$name:" -c "$cwd")"
  tmux send-keys -t "$pane" "$cmd" Enter
  rm -f "$closed"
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
  local focused agent f st pn
  focused=" $(viewing_panes | tr '\n' ' ') "
  for agent in $AGENTS; do
    for f in "$(agent_live_dir "$agent")"/*; do
      [ -f "$f" ] || continue
      IFS='|' read -r st _ pn _ _ < "$f"
      case "$focused" in *" $pn "*) ;; *) continue ;; esac
      [ "$st" = done ] && touch "$(agent_live_dir "$agent")/.viewed-$(basename "$f")"
    done
  done
  return 0
}

# Rebuilds the prompt cache for one chat when its transcript is newer than the cache.
ensure_index() {  # agent sid
  local out tpath d rec
  out="$CACHE_ROOT/$1/$2.txt"
  tpath="$(awk -F'\t' -v s="$2" '$1 == s { print $2; exit }' "$MAP")"
  if [ -z "$tpath" ] || [ ! -f "$tpath" ]; then
    # No transcript on disk: index the label, session, and cwd from the picker record.
    mkdir -p "$CACHE_ROOT/$1"
    if [ -f "$(agent_closed_dir "$1")/$2" ]; then
      chat_fallback_text "$1" closed "$(agent_closed_dir "$1")/$2" > "$out"
    elif [ -f "$(agent_live_dir "$1")/$2" ]; then
      chat_fallback_text "$1" live "$(agent_live_dir "$1")/$2" > "$out"
    fi
    return 0
  fi
  if [ -f "$out" ] && [ ! "$tpath" -nt "$out" ]; then return 0; fi
  mkdir -p "$(dirname "$out")"
  prompt_text "$1" "$tpath" > "$out.tmp" && mv "$out.tmp" "$out"
}

# Query handler. Empty query shows the list in time order. A query ranks rows by relevance:
# title mode matches the title, body mode matches the cached prompt text.
search_rows() {  # [query]
  local q="${1:-}" mode kind rows row
  mode="$(cat "$PICKER_MODE_FILE")"
  kind="$(cat "$PICKER_SEARCH_FILE")"
  printf '%s' "$q" > "$PICKER_QUERY_FILE"
  rows="$(list "$mode")"
  if [ -z "$q" ]; then
    [ -n "$rows" ] && printf '%s\n' "$rows"
    return 0
  fi
  [ -n "$rows" ] || return 0
  if [ "$kind" = body ]; then
    MAP="$(mktemp)"
    transcript_map > "$MAP"
    printf '%s\n' "$rows" | while IFS= read -r row; do
      ensure_index "$(printf '%s' "$row" | cut -f8)" "$(printf '%s' "$row" | cut -f4)"
    done
    rm -f "$MAP"
  fi
  printf '%s\n' "$rows" |
    awk -F'\t' -v kind="$kind" -v root="$CACHE_ROOT" 'BEGIN { OFS = "\t" } {
      # Title mode matches the title and summary. Body mode adds the prompt text.
      m = $3
      s = root "/" $8 "/" $4 ".summary"
      while ((getline line < s) > 0) m = m " " line
      close(s)
      if (kind == "body") {
        # Prompt text, then the facts and intent tokens.
        n = split(".txt .facts .intent", ext, " ")
        for (k = 1; k <= n; k++) {
          f = root "/" $8 "/" $4 ext[k]
          while ((getline line < f) > 0) m = m " " line
          close(f)
        }
      }
      print m, $0
    }' |
    fzf --filter="$q" --delimiter="$TAB" --nth=1 | cut -f2- || true
}

# Timed wrappers. Each call appends one metric line to $METRICS_FILE.
search() {  # [query]
  local t0 t1 out kind mode n
  t0="$(now_ms)"
  out="$(search_rows "$@")"
  t1="$(now_ms)"
  kind="$(cat "${PICKER_SEARCH_FILE:-/dev/null}" 2>/dev/null)"
  mode="$(cat "${PICKER_MODE_FILE:-/dev/null}" 2>/dev/null)"
  n="$(printf '%s' "$out" | grep -c .)"
  metric "{\"ts\":$(date +%s),\"ev\":\"search\",\"kind\":\"$kind\",\"mode\":\"$mode\",\"q_len\":${#1},\"ms\":$((t1 - t0)),\"rows\":$n}"
  [ -n "$out" ] && printf '%s\n' "$out"
  return 0
}

timed_list() {  # mode
  local t0 t1 out n
  t0="$(now_ms)"
  out="$(list "$1")"
  t1="$(now_ms)"
  n="$(printf '%s' "$out" | grep -c .)"
  metric "{\"ts\":$(date +%s),\"ev\":\"list\",\"mode\":\"$1\",\"ms\":$((t1 - t0)),\"rows\":$n}"
  [ -n "$out" ] && printf '%s\n' "$out"
  return 0
}

run_picker() {  # title list-mode closed-toggle-allowed
  local title="$1" mode="$2" selected grp sid pane agent binds=()
  PICKER_MODE_FILE="$(mktemp)"; PICKER_SCOPE_FILE="$(mktemp)"; PICKER_AGENT_FILE="$(mktemp)"
  PICKER_SEARCH_FILE="$(mktemp)"; PICKER_QUERY_FILE="$(mktemp)"
  export PICKER_MODE_FILE PICKER_SCOPE_FILE PICKER_AGENT_FILE PICKER_SEARCH_FILE PICKER_QUERY_FILE
  printf title > "$PICKER_SEARCH_FILE"; : > "$PICKER_QUERY_FILE"
  export PICKER_OPEN_SESSION="$(tmux display -p '#{session_name}')"
  export PICKER_CLOSED_TOGGLE="$3"
  printf '%s' "$mode" > "$PICKER_MODE_FILE"
  printf 'all' > "$PICKER_SCOPE_FILE"
  printf 'all' > "$PICKER_AGENT_FILE"
  trap 'rm -f "$PICKER_MODE_FILE" "$PICKER_SCOPE_FILE" "$PICKER_AGENT_FILE" "$PICKER_SEARCH_FILE" "$PICKER_QUERY_FILE"' EXIT

  for k in j k q / '?' esc s tab C P; do
    binds+=(--bind "$k:transform($SCRIPT --key '$k' {4})")
  done
  binds+=(--bind "change:reload($SCRIPT --search {q})")
  binds+=(--bind "y:transform($SCRIPT --key y {4})")

  selected="$(
    timed_list "$mode" |
      fzf --ansi --disabled --no-sort --reverse --delimiter="$TAB" --with-nth=6 \
          --prompt='> ' --pointer='>' --info=hidden --no-scrollbar --gutter=' ' \
          --border=rounded --border-label=" $title " --border-label-pos=top \
          --footer='Enter open · y copy id · s this session · C claude · P pi · Tab closed · q quit' --footer-border=line \
          --color='bg:-1,bg+:-1,fg:#cdd6f4,fg+:#ffbe5e,hl:#89b4fa,hl+:#ffbe5e,border:#ffbe5e,label:#ffbe5e:bold,prompt:#ffbe5e,pointer:#ffbe5e' \
          --preview="$SCRIPT --preview {5} {4} {8}" --preview-window='right:55%:border-left' \
          "${binds[@]}"
  )" || exit 0

  grp="$(printf '%s' "$selected" | cut -f1)"
  sid="$(printf '%s' "$selected" | cut -f4)"
  pane="$(printf '%s' "$selected" | cut -f5)"
  agent="$(printf '%s' "$selected" | cut -f8)"
  if [ "$grp" = 5 ]; then
    restore "$sid" "$agent"
  else
    jump "$pane" "$sid" "$agent"
  fi
}

case "${1:-}" in
  --count) count ;;
  --list) list "${2:-ALL}" ;;
  --preview) preview "${2:-}" "${3:-}" "${4:-}" ;;
  --key) key "${2:-}" "${3:-}" ;;
  --toggle-closed) toggle_closed ;;
  --toggle-scope) toggle_scope ;;
  --toggle-agent) toggle_agent "${2:-claude}" ;;
  --mark-focused) mark_focused ;;
  --search) search "${2:-}" ;;
  --refresh) search "$(cat "${PICKER_QUERY_FILE:-/dev/null}" 2>/dev/null)" ;;
  --unread) run_picker "Unread chats" UNREAD no ;;
  --all) run_picker "Chats" ALL yes ;;
  *)
    echo "usage: agent-chats.sh --count | --unread | --all | --list MODE | --preview PANE SID AGENT | --mark-focused" >&2
    exit 1
    ;;
esac
