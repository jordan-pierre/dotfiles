#!/usr/bin/env bash
# Reopens the agent sessions (Claude Code and pi) saved by agent-snapshot.sh. Runs as
# tmux-resurrect's post-restore hook. For each saved session it types the resume command
# ("claude --resume <id>" or "pi --session <file>") into the restored pane, if the pane
# is at a shell prompt in the saved directory.
#
# A session is skipped when:
#   - its end was recorded after the snapshot (you closed it, so don't reopen it)
#   - its transcript or session file is gone
#   - its directory is gone
#   - its pane is missing, not at a shell, or in a different directory
#
# Off switch: touch $TMUX_STATE_DIR/agent-resume.disabled before a restart.
# Log: $TMUX_STATE_DIR/agent-resume.log
# Snapshots from before the agent column existed count as Claude sessions.
# Written for macOS bash 3.2.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/agent-lib.sh"

STATE_DIR="${TMUX_STATE_DIR:-$HOME/.local/state/tmux}"
SNAPSHOT="$STATE_DIR/agent-sessions.tsv"
LOG="$STATE_DIR/agent-resume.log"
TAB="$(printf '\t')"

log() {
  mkdir -p "$STATE_DIR"
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"
}

[ -f "$STATE_DIR/agent-resume.disabled" ] && { log "disabled by agent-resume.disabled; nothing resumed"; exit 0; }
[ -f "$SNAPSHOT" ] || exit 0

saved="$(head -1 "$SNAPSHOT" | cut -f2)"
case "$saved" in ''|*[!0-9]*) log "snapshot header is invalid; nothing resumed"; exit 0 ;; esac

tail -n +2 "$SNAPSHOT" | while IFS="$TAB" read -r sid sess win pane path label agent; do
  name="${label:-$sid}"
  agent="${agent:-claude}"

  closed="$(agent_closed_dir "$agent")/$sid"
  if [ -f "$closed" ]; then
    ended="$(cut -d'|' -f1 < "$closed")"
    case "$ended" in ''|*[!0-9]*) ;; *)
      if [ "$ended" -gt "$saved" ]; then
        log "skip $agent $sid \"$name\": ended after the snapshot"
        continue
      fi ;;
    esac
  fi

  if [ -z "$(agent_session_file "$agent" "$sid")" ]; then
    log "skip $agent $sid \"$name\": session file not found"
    continue
  fi

  if [ ! -d "$path" ]; then
    log "skip $agent $sid \"$name\": directory $path not found"
    continue
  fi

  pane_id="$(tmux display -p -t "$sess:$win.$pane" '#{pane_id}' 2>/dev/null)"
  if [ -z "$pane_id" ]; then
    log "skip $agent $sid \"$name\": pane $sess:$win.$pane not found"
    continue
  fi

  cur_cmd="$(tmux display -p -t "$pane_id" '#{pane_current_command}')"
  cur_path="$(tmux display -p -t "$pane_id" '#{pane_current_path}')"
  case "$cur_cmd" in
    zsh|bash|sh|fish) ;;
    *) log "skip $agent $sid \"$name\": pane $sess:$win.$pane is running $cur_cmd"; continue ;;
  esac
  if [ "$cur_path" != "$path" ]; then
    log "skip $agent $sid \"$name\": pane is in $cur_path, saved in $path"
    continue
  fi

  cmd="$(agent_resume_command "$agent" "$sid")" || { log "skip $agent $sid \"$name\": no resume command"; continue; }
  printf -v quoted_path '%q' "$path"
  tmux send-keys -t "$pane_id" "cd $quoted_path && $cmd" Enter
  log "resumed $agent $sid \"$name\" in $sess:$win.$pane"
done
