#!/usr/bin/env bash
# Keeps the tmux chat popups and the status-bar count in step with Claude Code and pi.
# Usage: agent-chat-state.sh <claude|pi> <start|running|permission|done|end>
# Hook JSON (session_id, transcript_path, cwd) arrives on stdin. The pi extension sends the same JSON.
#
#   ~/.agents/chats/<agent>/live/<session-id>        state|epoch|pane|cwd|label
#   ~/.agents/chats/<agent>/live/.viewed-<session-id> marker: finished chat has been read
#   ~/.agents/chats/<agent>/closed/<session-id>      ended|cwd|label|session|pane
#
# Override the root with AGENT_CHATS_DIR. Written for macOS bash 3.2.

agent="${1:-}"
event="${2:-}"
case "$agent" in claude|pi) ;; *) exit 0 ;; esac

root="${AGENT_CHATS_DIR:-$HOME/.agents/chats}/$agent"
live="$root/live"
closed="$root/closed"
mkdir -p "$live" "$closed"

input="$(cat)"
sid="$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)"
[ -n "$sid" ] || exit 0
tpath="$(printf '%s' "$input" | jq -r '.transcript_path // empty' 2>/dev/null)"
hook_cwd="$(printf '%s' "$input" | jq -r '.cwd // empty' 2>/dev/null)"
now="$(date +%s)"
file="$live/$sid"
viewed="$live/.viewed-$sid"

# One line, no field separators.
clean() {
  printf '%s' "$1" | tr '\n\r\t|' '    ' | cut -c1-80
}

# Chat title. Claude: the ai-title record, else the first typed prompt.
# pi: the session_info name, set by /name.
label_from_transcript() {
  local t
  [ -n "$tpath" ] && [ -f "$tpath" ] || return 0
  if [ "$agent" = pi ]; then
    t="$(jq -rs '[.[] | select(.type == "session_info") | .name] | last // empty' "$tpath" 2>/dev/null)"
  else
    t="$(jq -rs '[.[] | select(.type == "ai-title") | .aiTitle] | last // empty' "$tpath" 2>/dev/null)"
    if [ -z "$t" ]; then
      t="$(jq -rs '[.[] | select(.type == "user") | .message.content | select(type == "string")] | first // empty' "$tpath" 2>/dev/null)"
    fi
  fi
  clean "$t"
}

st=""; pn=""; cw=""; lb=""
if [ -f "$file" ]; then
  IFS='|' read -r st _ pn cw lb < "$file"
fi
cwd="${hook_cwd:-$cw}"
label="$lb"
pane="${TMUX_PANE:-$pn}"

write_live() {  # state
  printf '%s|%s|%s|%s|%s\n' "$1" "$now" "$pane" "$cwd" "$label" > "$live/.tmp-$sid" \
    && mv -f "$live/.tmp-$sid" "$file"
}

case "$event" in
  start)
    [ -n "$label" ] || label="$(label_from_transcript)"
    write_live idle
    ;;
  running)
    rm -f "$viewed"
    write_live running
    ;;
  permission)
    [ -n "$label" ] || label="$(label_from_transcript)"
    write_live permission
    ;;
  done)
    [ -n "$label" ] || label="$(label_from_transcript)"
    write_live done
    ;;
  end)
    [ -n "$label" ] || label="$(label_from_transcript)"
    session=""
    [ -n "$pane" ] && session="$(tmux display -p -t "$pane" '#{session_name}' 2>/dev/null)"
    printf '%s|%s|%s|%s|%s\n' "$now" "$cwd" "$label" "$session" "$pane" > "$closed/$sid"
    rm -f "$file" "$viewed"
    ;;
esac

exit 0
