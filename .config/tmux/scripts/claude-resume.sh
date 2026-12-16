#!/usr/bin/env bash
# Reopens the Claude Code sessions saved by claude-snapshot.sh. Runs as
# tmux-resurrect's post-restore hook. For each saved session it types
# "cd <dir> && claude --resume <session-id>" into the restored pane, if the pane
# is at a shell prompt in the saved directory.
#
# A session is skipped when:
#   - its end was recorded after the snapshot (you closed it, so don't reopen it)
#   - its transcript file is gone
#   - its directory is gone
#   - its pane is missing, not at a shell, or in a different directory
#
# Off switch: touch $TMUX_STATE_DIR/claude-resume.disabled before a restart.
# Log: $TMUX_STATE_DIR/claude-resume.log
# Written for macOS bash 3.2.

CHATS_DIR="${CLAUDE_CHATS_DIR:-$HOME/.claude/chats}"
PROJECTS_DIR="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}"
STATE_DIR="${TMUX_STATE_DIR:-$HOME/.local/state/tmux}"
SNAPSHOT="$STATE_DIR/claude-sessions.tsv"
LOG="$STATE_DIR/claude-resume.log"
TAB="$(printf '\t')"

log() {
  mkdir -p "$STATE_DIR"
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"
}

[ -f "$STATE_DIR/claude-resume.disabled" ] && { log "disabled by claude-resume.disabled; nothing resumed"; exit 0; }
[ -f "$SNAPSHOT" ] || exit 0

saved="$(head -1 "$SNAPSHOT" | cut -f2)"
case "$saved" in ''|*[!0-9]*) log "snapshot header is invalid; nothing resumed"; exit 0 ;; esac

tail -n +2 "$SNAPSHOT" | while IFS="$TAB" read -r sid sess win pane path label; do
  name="${label:-$sid}"

  closed="$CHATS_DIR/closed/$sid"
  if [ -f "$closed" ]; then
    ended="$(cut -d'|' -f1 < "$closed")"
    case "$ended" in ''|*[!0-9]*) ;; *)
      if [ "$ended" -gt "$saved" ]; then
        log "skip $sid \"$name\": ended after the snapshot"
        continue
      fi ;;
    esac
  fi

  if [ -z "$(find "$PROJECTS_DIR" -maxdepth 2 -name "$sid.jsonl" 2>/dev/null | head -1)" ]; then
    log "skip $sid \"$name\": transcript not found"
    continue
  fi

  if [ ! -d "$path" ]; then
    log "skip $sid \"$name\": directory $path not found"
    continue
  fi

  pane_id="$(tmux display -p -t "$sess:$win.$pane" '#{pane_id}' 2>/dev/null)"
  if [ -z "$pane_id" ]; then
    log "skip $sid \"$name\": pane $sess:$win.$pane not found"
    continue
  fi

  cur_cmd="$(tmux display -p -t "$pane_id" '#{pane_current_command}')"
  cur_path="$(tmux display -p -t "$pane_id" '#{pane_current_path}')"
  case "$cur_cmd" in
    zsh|bash|sh|fish) ;;
    *) log "skip $sid \"$name\": pane $sess:$win.$pane is running $cur_cmd"; continue ;;
  esac
  if [ "$cur_path" != "$path" ]; then
    log "skip $sid \"$name\": pane is in $cur_path, saved in $path"
    continue
  fi

  printf -v quoted_path '%q' "$path"
  tmux send-keys -t "$pane_id" "cd $quoted_path && claude --resume $sid" Enter
  log "resumed $sid \"$name\" in $sess:$win.$pane"
done
