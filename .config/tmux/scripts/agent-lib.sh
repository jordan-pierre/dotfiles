#!/usr/bin/env bash
# Shared helpers for the agent chat scripts (agent-chats.sh, agent-snapshot.sh, agent-resume.sh).
# Agents: claude and pi. Chat state lives in $AGENT_CHATS_ROOT/<agent>/{live,closed}, written by
# ~/.claude/hooks/agent-chat-state.sh. Written for macOS bash 3.2.

AGENT_CHATS_ROOT="${AGENT_CHATS_DIR:-$HOME/.agents/chats}"
CLAUDE_PROJECTS_DIR="${CLAUDE_PROJECTS_DIR:-$HOME/.claude/projects}"
PI_SESSIONS_DIR="${PI_SESSIONS_DIR:-$HOME/.pi/agent/sessions}"
AGENTS="claude pi"

agent_live_dir() { printf '%s/%s/live' "$AGENT_CHATS_ROOT" "$1"; }
agent_closed_dir() { printf '%s/%s/closed' "$AGENT_CHATS_ROOT" "$1"; }

# TTYs running an agent, one "tty agent" line each. The process command basename is the agent name.
agent_ttys() {
  ps -Ao tty,command 2>/dev/null | awk '
    $1 != "??" { n = split($2, p, "/"); if (p[n] == "claude" || p[n] == "pi") print $1, p[n] }
  ' | sort -u
}

# Path to the transcript or session file for a session id, if it exists.
agent_session_file() {  # agent sid
  case "$1" in
    claude) find "$CLAUDE_PROJECTS_DIR" -maxdepth 2 -name "$2.jsonl" 2>/dev/null | head -1 ;;
    pi) find "$PI_SESSIONS_DIR" -name "*_$2.jsonl" 2>/dev/null | head -1 ;;
  esac
}

# Chat title from a session file: the Claude /rename or auto title, or the pi /name.
agent_session_label() {  # agent file
  local t
  [ -n "$2" ] && [ -f "$2" ] || return 0
  case "$1" in
    claude)
      t="$(grep '"type":"agent-name"' "$2" | tail -1 | jq -r '.agentName // empty' 2>/dev/null)"
      [ -n "$t" ] || t="$(grep '"type":"ai-title"' "$2" | tail -1 | jq -r '.aiTitle // empty' 2>/dev/null)"
      ;;
    pi)
      t="$(grep '"type":"session_info"' "$2" | tail -1 | jq -r '.name // empty' 2>/dev/null)"
      ;;
  esac
  printf '%s' "$t" | tr '\t\n' '  '
}

# The shell command that reopens a session.
agent_resume_command() {  # agent sid
  local f
  case "$1" in
    claude) printf 'claude --resume %s' "$2" ;;
    pi)
      f="$(agent_session_file pi "$2")"
      [ -n "$f" ] || return 1
      printf 'pi --session %q' "$f"
      ;;
  esac
}

CACHE_ROOT="${AGENT_CHAT_CACHE_DIR:-$HOME/.cache/agent-chats}"

# Maps a session id to its transcript path, one "sid<TAB>path" line per file. Run once per search.
transcript_map() {
  find "$CLAUDE_PROJECTS_DIR" -maxdepth 2 -name '*.jsonl' 2>/dev/null |
    awk -F/ '{ f = $NF; sub(/\.jsonl$/, "", f); printf "%s\t%s\n", f, $0 }'
  find "$PI_SESSIONS_DIR" -name '*.jsonl' 2>/dev/null |
    awk -F/ '{ f = $NF; sub(/\.jsonl$/, "", f); sub(/^.*_/, "", f); printf "%s\t%s\n", f, $0 }'
}

# jq helpers for prompt text. A line is noise when it is mostly symbols (pasted ASCII art, box
# drawing, screen dumps) or is pi's startup text. Each prompt is cut to 500 characters.
PROMPT_CLEAN_JQ='
def noisy: length >= 8 and (([match("[A-Za-z0-9 ]"; "g")] | length) * 2 < length);
def keep: (noisy | not) and (startswith("Warning:") | not) and (startswith("Press ctrl+o") | not);
def words: split(" ") | map(select(test("[\u2500-\u259f]") | not)) | join(" ");
def clean: split("\n") | map(select(keep)) | join("\n") | words | .[0:500];
'

# Your prompts from one transcript, joined on one line and cut to 4000 characters.
# Claude tool results and slash-command wrappers are left out. Noise lines and long prompts are trimmed.
prompt_text() {  # agent path
  case "$1" in
    claude)
      jq -r "$PROMPT_CLEAN_JQ"'select(.type == "user") | .message.content | select(type == "string") | select(startswith("<") | not) | clean' "$2" 2>/dev/null ;;
    pi)
      jq -r "$PROMPT_CLEAN_JQ"'select(.type == "message" and .message.role == "user") | .message.content | (if type == "string" then . else ([.[]? | select(.type == "text") | .text] | join("\n")) end) | clean' "$2" 2>/dev/null ;;
  esac | tr '\t\n\r' '   ' | cut -c1-4000
}

# Tool and file facts from one transcript, as search tokens on one line, such as
# "tool:bash tool:edit file:agent-lib.sh cwd:dotfiles". Read from the transcript, not the model.
facts_from_transcript() {  # agent path
  local calls cwd tools files
  case "$1" in
    claude)
      calls="$(jq -c 'select(.type == "assistant") | .message.content[]? | select(.type == "tool_use") | {name, p: (.input.file_path // .input.path // .input.notebook_path // "")}' "$2" 2>/dev/null)"
      cwd="$(jq -r 'select(.cwd) | .cwd' "$2" 2>/dev/null | head -1)" ;;
    pi)
      calls="$(jq -c 'select(.type == "message" and .message.role == "assistant") | .message.content[]? | select(.type == "toolCall") | {name, p: ((.arguments | fromjson?) // {} | (.path // .file_path // ""))}' "$2" 2>/dev/null)"
      cwd="$(jq -r 'select(.type == "session") | .cwd' "$2" 2>/dev/null | head -1)" ;;
    *) return 0 ;;
  esac
  tools="$(printf '%s\n' "$calls" | jq -r '.name' 2>/dev/null | tr '[:upper:]' '[:lower:]' | sort -u | sed 's/^/tool:/')"
  files="$(printf '%s\n' "$calls" | jq -r 'select(.p != "") | .p' 2>/dev/null | awk -F/ '{ print $NF }' | sort -u | head -20 | sed 's/^/file:/')"
  cwd="$(basename "$cwd" 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  { printf '%s\n' "$tools" "$files"; [ -n "$cwd" ] && printf 'cwd:%s\n' "$cwd"; } | grep -v '^$' | paste -sd' ' -
}

# Search text for a chat with no transcript on disk: its label, session, and cwd from the picker record.
chat_fallback_text() {  # agent dir record-file
  local sess="" cw="" lb=""
  case "$2" in
    closed) IFS='|' read -r _ cw lb sess _ < "$3" ;;
    live) IFS='|' read -r _ _ _ cw lb < "$3" ;;
  esac
  printf 'no-transcript label: %s session: %s cwd: %s\n' "$lb" "$sess" "$cw"
}

# Metrics: one JSON object per line in $METRICS_FILE, written by the summary job and the picker.
METRICS_FILE="$CACHE_ROOT/metrics.jsonl"
RETAIN_DAYS=30

now_ms() { perl -MTime::HiRes=time -e 'printf("%d\n", time() * 1000)'; }

metric() {  # json-line
  mkdir -p "$CACHE_ROOT"
  printf '%s\n' "$1" >> "$METRICS_FILE"
}

# Drops metric lines older than RETAIN_DAYS. Called by the summary job.
prune_metrics() {
  [ -f "$METRICS_FILE" ] || return 0
  local cutoff=$(( $(date +%s) - RETAIN_DAYS * 86400 ))
  jq -c --argjson c "$cutoff" 'select(.ts >= $c)' "$METRICS_FILE" > "$METRICS_FILE.tmp" 2>/dev/null &&
    mv "$METRICS_FILE.tmp" "$METRICS_FILE"
}
