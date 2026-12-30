#!/usr/bin/env bash
# Writes search keywords for agent chats, for the picker. Run every 10 minutes by launchd
# (see com.jordan.agent-summarize.plist in ~/Library/LaunchAgents).
#
# Each run summarizes chats that have a picker record (live or closed), whose transcript has been
# idle for IDLE_SECONDS, and whose prompts changed since the last summary. A run makes at most
# MAX_PER_RUN model calls. Shell does everything except the model call.
#
#   $CACHE_ROOT/<agent>/<sid>.summary      comma-separated search keywords
#   $CACHE_ROOT/<agent>/<sid>.summary.meta "prompt-checksum transcript-mtime"
#   $CACHE_ROOT/summarize.log              one line per run and per error
#   $METRICS_FILE                          one JSON line per model call and per run
#
# Model: AGENT_SUMMARY_MODEL (default qwen3.5:9b) on the Ollama server at OLLAMA_URL.
# Grounding: a keyword is kept only if it appears in the prompt text (case-insensitive).
# Written for macOS bash 3.2.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/agent-lib.sh"

MODEL="${AGENT_SUMMARY_MODEL:-qwen3.5:9b}"
OLLAMA_URL="${OLLAMA_URL:-http://localhost:11434}"
IDLE_SECONDS=300
MAX_PER_RUN=10
LOG="$CACHE_ROOT/summarize.log"
LOCK="$CACHE_ROOT/.summarize.lock"
now="$(date +%s)"
run_t0="$(now_ms)"

log() {
  mkdir -p "$CACHE_ROOT"
  printf '%s %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*" >> "$LOG"
}

# One run at a time. A lock older than 30 minutes is treated as left behind by a crash.
mkdir -p "$CACHE_ROOT"
if ! mkdir "$LOCK" 2>/dev/null; then
  if [ -n "$(find "$LOCK" -maxdepth 0 -mmin +30 2>/dev/null)" ]; then
    rm -rf "$LOCK"
    mkdir "$LOCK" 2>/dev/null || exit 0
  else
    exit 0
  fi
fi
MAP="$(mktemp)"
RAW="$(mktemp)"
trap 'rm -rf "$LOCK" "$MAP" "$RAW"' EXIT

if ! curl -s -m 3 "$OLLAMA_URL/api/version" >/dev/null 2>&1; then
  log "skipped: Ollama not reachable at $OLLAMA_URL"
  metric "{\"ts\":$now,\"ev\":\"run\",\"skipped\":\"ollama-down\"}"
  exit 0
fi

prune_metrics
transcript_map > "$MAP"
setup_ms=$(( $(now_ms) - run_t0 ))

# Writes the raw model response to $RAW and prints the grounded keywords: one line, duplicates removed.
# A keyword is grounded when it appears in the prompt text. Invented keywords are dropped.
# Keywords line and intent label from the raw model response in $RAW. The response is JSON with
# "intent" and "keywords". A response that is not JSON is read as the keywords line.
keywords_from_raw() {
  local resp kw
  resp="$(jq -r '.response // empty' "$RAW" 2>/dev/null)"
  kw="$(printf '%s' "$resp" | jq -r 'if type == "object" then (.keywords // "") else empty end' 2>/dev/null)"
  [ -n "$kw" ] || kw="$resp"
  printf '%s' "$kw"
}

# The intent label, or nothing when the model gave a label outside the fixed set.
intent_from_raw() {
  local resp label
  resp="$(jq -r '.response // empty' "$RAW" 2>/dev/null)"
  label="$(printf '%s' "$resp" | jq -r 'if type == "object" then (.intent // "") else empty end' 2>/dev/null | tr '[:upper:]' '[:lower:]')"
  case "$label" in
    feature|debug|customization|exploration|setup|other) printf '%s' "$label" ;;
  esac
}

summarize() {  # prompt-text
  local body raw_kw
  body="$(jq -n --arg m "$MODEL" --arg p "$1" '{
    model: $m, think: false, stream: false, keep_alive: 0, format: "json",
    options: { num_ctx: 4096, num_predict: 200, temperature: 0.1 },
    prompt: ("Read these prompts a user typed to an AI coding assistant. Return a JSON object with two keys.\n\"intent\": exactly one of feature, debug, customization, exploration, setup, other. feature adds something new. debug fixes an error or a failure. customization changes how a tool looks or behaves. exploration asks how something works or looks something up. setup installs or configures.\n\"keywords\": a string of 8 to 20 comma-separated lowercase terms. Include products, tools, libraries, repos, file names, config keys, services, error names, and the task in 1 to 3 words. Keep exact spellings from the text, such as pi.dev or pyproject.toml. No sentences. No first person. No words like \"user\" or \"request\".\n\nPrompts:\n" + $p)
  }')"
  curl -s -m 180 "$OLLAMA_URL/api/generate" -d "$body" > "$RAW"
  raw_kw="$(keywords_from_raw | tr '\n\t\r' '   ' |
    tr ',' '\n' | sed 's/^ *//; s/ *$//' | grep -v '^$' | awk '!seen[$0]++')"
  # A term that is not in the prompt as a whole may be several keywords run together with spaces.
  # Keep its words that are in the prompt.
  printf '%s\n' "$raw_kw" | P="$1" awk '
    BEGIN { p = tolower(ENVIRON["P"]) }
    {
      t = tolower($0)
      if (t == "") next
      if (index(p, t) > 0) { print $0; next }
      n = split($0, w, " ")
      for (i = 1; i <= n; i++) {
        u = tolower(w[i])
        if (u != "" && index(p, u) > 0) print w[i]
      }
    }' | awk '!seen[tolower($0)]++' | paste -sd, - | sed 's/,/, /g'
}

# Closed chats with no prompts are removed from the picker, with their cache files. The transcript is kept.
# Live chats are never removed. An empty live chat may still be starting.
EMPTY_SUM="$(printf '' | cksum | cut -d' ' -f1)"
remove_empty() {  # agent sid dir
  rm -f "$AGENT_CHATS_ROOT/$1/$3/$2" "$CACHE_ROOT/$1/$2.summary" "$CACHE_ROOT/$1/$2.summary.meta" "$CACHE_ROOT/$1/$2.txt"
  removed=$((removed + 1))
  metric "{\"ts\":$now,\"ev\":\"removed_empty\",\"agent\":\"$1\"}"
  log "removed empty closed chat $1 $2"
}

calls=0; written=0; errors=0; removed=0; eligible=0; up_to_date=0; pending_idle=0; pending_capped=0
for agent in $AGENTS; do
  for dir in live closed; do
    for rec in "$AGENT_CHATS_ROOT/$agent/$dir"/*; do
      [ -f "$rec" ] || continue
      sid="$(basename "$rec")"
      case "$sid" in .*) continue ;; esac

      tpath="$(awk -F'\t' -v s="$sid" '$1 == s { print $2; exit }' "$MAP")"
      [ -n "$tpath" ] && [ -f "$tpath" ] || continue
      eligible=$((eligible + 1))

      mtime="$(stat -f %m "$tpath")"
      if [ $((now - mtime)) -lt "$IDLE_SECONDS" ]; then pending_idle=$((pending_idle + 1)); continue; fi

      out="$CACHE_ROOT/$agent/$sid.summary"
      meta="$CACHE_ROOT/$agent/$sid.summary.meta"
      if [ -f "$meta" ] && [ "$(awk '{ print $2 }' "$meta")" = "$mtime" ]; then
        if [ "$dir" = closed ] && [ "$(awk '{ print $1 }' "$meta")" = "$EMPTY_SUM" ]; then
          remove_empty "$agent" "$sid" "$dir"; continue
        fi
        up_to_date=$((up_to_date + 1)); continue
      fi

      prompts="$(prompt_text "$agent" "$tpath")"
      sum="$(printf '%s' "$prompts" | cksum | cut -d' ' -f1)"
      if [ -f "$meta" ] && [ "$(awk '{ print $1 }' "$meta")" = "$sum" ]; then
        printf '%s %s\n' "$sum" "$mtime" > "$meta"   # prompts unchanged; only the transcript was touched
        up_to_date=$((up_to_date + 1)); continue
      fi
      if [ -z "$prompts" ]; then
        if [ "$dir" = closed ]; then remove_empty "$agent" "$sid" "$dir"; continue; fi
        printf '%s %s\n' "$sum" "$mtime" > "$meta"
        up_to_date=$((up_to_date + 1)); continue
      fi

      # Tool and file facts come from the transcript, so they are written even when the model call fails.
      mkdir -p "$CACHE_ROOT/$agent"
      facts_from_transcript "$agent" "$tpath" > "$CACHE_ROOT/$agent/$sid.facts.tmp" && mv "$CACHE_ROOT/$agent/$sid.facts.tmp" "$CACHE_ROOT/$agent/$sid.facts"
      if [ "$calls" -ge "$MAX_PER_RUN" ]; then pending_capped=$((pending_capped + 1)); continue; fi
      calls=$((calls + 1))
      : > "$RAW"
      text="$(summarize "$prompts")"
      if [ -z "$text" ]; then
        errors=$((errors + 1))
        log "error: no grounded keywords for $agent $sid (raw bytes $(wc -c < "$RAW" | tr -d " "), response: $(jq -r ".response // empty" "$RAW" 2>/dev/null | head -c 120 | tr "\n" " "))"
        metric "{\"ts\":$now,\"ev\":\"model_call\",\"agent\":\"$agent\",\"ok\":false}"
        continue
      fi

      mkdir -p "$(dirname "$out")"
      printf '%s\n' "$text" > "$out.tmp" && mv "$out.tmp" "$out"
      intent="$(intent_from_raw)"
      if [ -n "$intent" ]; then printf 'intent:%s\n' "$intent" > "$CACHE_ROOT/$agent/$sid.intent"; else rm -f "$CACHE_ROOT/$agent/$sid.intent"; fi
      printf '%s %s\n' "$sum" "$mtime" > "$meta"
      written=$((written + 1))

      kw_total="$(keywords_from_raw | tr ',' '\n' | sed 's/^ *//; s/ *$//' | grep -c -v '^$' || true)"
      kw_grounded="$(printf '%s' "$text" | tr ',' '\n' | sed 's/^ *//; s/ *$//' | grep -c -v '^$' || true)"
      jq -c --arg agent "$agent" --arg model "$MODEL" --argjson ts "$now" \
        --argjson pchars "${#prompts}" --argjson kt "$kw_total" --argjson kg "$kw_grounded" '{
          ts: $ts, ev: "model_call", agent: $agent, model: $model, ok: true,
          prompt_chars: $pchars, prompt_tokens: .prompt_eval_count, output_tokens: .eval_count,
          total_ms: (.total_duration / 1e6), load_ms: (.load_duration / 1e6),
          prompt_eval_ms: (.prompt_eval_duration / 1e6), eval_ms: (.eval_duration / 1e6),
          tok_per_s: (if .eval_duration > 0 then .eval_count / (.eval_duration / 1e9) else null end),
          keywords: $kt, grounded: $kg
        }' "$RAW" >> "$METRICS_FILE"
      log "summarized $agent $sid"
    done
  done
done

run_ms=$(( $(now_ms) - run_t0 ))
metric "{\"ts\":$now,\"ev\":\"run\",\"run_ms\":$run_ms,\"setup_ms\":$setup_ms,\"eligible\":$eligible,\"up_to_date\":$up_to_date,\"pending_idle\":$pending_idle,\"pending_capped\":$pending_capped,\"summarized\":$written,\"removed_empty\":$removed,\"errors\":$errors,\"model_calls\":$calls}"
log "run done: wrote $written, removed $removed empty, model calls $calls, errors $errors, up to date $up_to_date, waiting $((pending_idle + pending_capped))"
