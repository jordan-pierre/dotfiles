#!/usr/bin/env bash
# Records which agent session (Claude Code or pi) runs in which tmux pane, so agent-resume.sh
# can reopen them after a restart. Runs as tmux-resurrect's post-save hook.
#
# Output: $TMUX_STATE_DIR/agent-sessions.tsv (default ~/.local/state/tmux)
#   line 1: "#saved<TAB><epoch>"
#   other lines: session_id, tmux_session, window_index, pane_index, cwd, label, agent
#
# With no agent panes, or none with a known session, the previous snapshot stays.
# Written for macOS bash 3.2.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/agent-lib.sh"

STATE_DIR="${TMUX_STATE_DIR:-$HOME/.local/state/tmux}"
SNAPSHOT="$STATE_DIR/agent-sessions.tsv"
TAB="$(printf '\t')"

ttys="$(agent_ttys)"
[ -n "$ttys" ] || exit 0

mkdir -p "$STATE_DIR"
now="$(date +%s)"
out="$(mktemp "$STATE_DIR/.snapshot.XXXXXX")"
printf '#saved\t%s\n' "$now" > "$out"
rows=0

while IFS="$TAB" read -r pane_id sess win pane tty path; do
  line="$(printf '%s\n' "$ttys" | awk -v t="${tty#/dev/}" '$1 == t { print; exit }')"
  [ -n "$line" ] || continue
  agent="${line#* }"

  # The newest live record whose pane is this pane is the session in it.
  sid=""; best=0
  for f in "$(agent_live_dir "$agent")"/*; do
    [ -f "$f" ] || continue
    IFS='|' read -r _state epoch fpane _cwd _label < "$f"
    if [ "$fpane" = "$pane_id" ] && [ "$epoch" -ge "$best" ]; then
      best="$epoch"; sid="$(basename "$f")"
    fi
  done
  [ -n "$sid" ] || continue

  label="$(agent_session_label "$agent" "$(agent_session_file "$agent" "$sid")")"
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$sid" "$sess" "$win" "$pane" "$path" "$label" "$agent" >> "$out"
  rows=$((rows + 1))
done < <(tmux list-panes -a -F "#{pane_id}${TAB}#{session_name}${TAB}#{window_index}${TAB}#{pane_index}${TAB}#{pane_tty}${TAB}#{pane_current_path}" 2>/dev/null)

if [ "$rows" -eq 0 ]; then
  rm -f "$out"
  exit 0
fi
mv "$out" "$SNAPSHOT"
