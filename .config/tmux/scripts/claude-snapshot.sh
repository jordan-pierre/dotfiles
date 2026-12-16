#!/usr/bin/env bash
# Records which Claude Code session runs in which tmux pane, so claude-resume.sh
# can reopen them after a restart. Runs as tmux-resurrect's post-save hook.
#
# Output: $TMUX_STATE_DIR/claude-sessions.tsv (default ~/.local/state/tmux)
#   line 1: "#saved<TAB><epoch>"
#   other lines: session_id, tmux_session, window_index, pane_index, cwd, label
#
# With no Claude panes, or none with a known session, the previous snapshot stays.
# Written for macOS bash 3.2.

CHATS_DIR="${CLAUDE_CHATS_DIR:-$HOME/.claude/chats}"
PROJECTS_DIR="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}"
STATE_DIR="${TMUX_STATE_DIR:-$HOME/.local/state/tmux}"
SNAPSHOT="$STATE_DIR/claude-sessions.tsv"
TAB="$(printf '\t')"

# TTYs with a process whose command is "claude" (same check as claude-chats.sh).
claude_ttys() {
  ps -Ao tty,command 2>/dev/null | awk '
    $1 != "??" { n = split($2, p, "/"); if (p[n] == "claude") print $1 }
  ' | sort -u
}

# Chat title: the name set with /rename, else Claude's auto title.
session_label() {
  local tpath="$1" t
  [ -n "$tpath" ] && [ -f "$tpath" ] || return 0
  t="$(grep '"type":"agent-name"' "$tpath" | tail -1 | jq -r '.agentName // empty' 2>/dev/null)"
  [ -n "$t" ] || t="$(grep '"type":"ai-title"' "$tpath" | tail -1 | jq -r '.aiTitle // empty' 2>/dev/null)"
  printf '%s' "$t" | tr '\t\n' '  '
}

ttys="$(claude_ttys)"
[ -n "$ttys" ] || exit 0

mkdir -p "$STATE_DIR"
now="$(date +%s)"
out="$(mktemp "$STATE_DIR/.snapshot.XXXXXX")"
printf '#saved\t%s\n' "$now" > "$out"
rows=0

while IFS="$TAB" read -r pane_id sess win pane tty path; do
  printf '%s\n' "$ttys" | grep -qxF "${tty#/dev/}" || continue

  # The newest live record whose pane is this pane is the session in it.
  sid=""; best=0
  for f in "$CHATS_DIR/live"/*; do
    [ -f "$f" ] || continue
    IFS='|' read -r _state epoch fpane _cwd _label < "$f"
    if [ "$fpane" = "$pane_id" ] && [ "$epoch" -ge "$best" ]; then
      best="$epoch"; sid="$(basename "$f")"
    fi
  done
  [ -n "$sid" ] || continue

  tpath="$(find "$PROJECTS_DIR" -maxdepth 2 -name "$sid.jsonl" 2>/dev/null | head -1)"
  label="$(session_label "$tpath")"
  printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$sid" "$sess" "$win" "$pane" "$path" "$label" >> "$out"
  rows=$((rows + 1))
done < <(tmux list-panes -a -F "#{pane_id}${TAB}#{session_name}${TAB}#{window_index}${TAB}#{pane_index}${TAB}#{pane_tty}${TAB}#{pane_current_path}" 2>/dev/null)

if [ "$rows" -eq 0 ]; then
  rm -f "$out"
  exit 0
fi
mv "$out" "$SNAPSHOT"
