#!/usr/bin/env bash
# Reports speed and search quality for the chat picker and the summary job.
# Usage:
#   agent-metrics.sh report [RUNS]   summary job and picker timings from $METRICS_FILE
#   agent-metrics.sh eval            run the search test set and score the ranks
# Test set: $EVAL_FILE, one query per line: kind<TAB>query<TAB>expected session id.
# Lines that start with # are skipped. Written for macOS bash 3.2.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
. "$SCRIPT_DIR/agent-lib.sh"
EVAL_FILE="$CACHE_ROOT/search-eval.tsv"

report() {  # [runs]
  local runs="${1:-20}"
  [ -f "$METRICS_FILE" ] || { echo "no metrics yet: $METRICS_FILE"; return 0; }
  jq -rs --argjson n "$runs" '
    def pct($p): sort | if length == 0 then null else .[((length - 1) * $p) | floor] end;
    def r1: if . == null then "-" else (. * 10 | round / 10 | tostring) end;
    . as $all
    | ([$all[] | select(.ev == "run" and .skipped == null)] | .[-$n:]) as $runs
    | ([$all[] | select(.ev == "model_call" and .ok == true)]) as $calls
    | ([$all[] | select(.ev == "search")]) as $searches
    | ([$all[] | select(.ev == "list")]) as $lists
    | "Summary job (last \($runs | length) runs)",
      "  run time ms      median \($runs | map(.run_ms) | pct(0.5) | r1)   p95 \($runs | map(.run_ms) | pct(0.95) | r1)",
      "  setup ms         median \($runs | map(.setup_ms) | pct(0.5) | r1)",
      "  model calls/run  median \($runs | map(.model_calls) | pct(0.5) | r1)",
      "  errors (all)     \([$all[] | select(.ev == "run") | .errors // 0] | add // 0)",
      "  waiting now      \(($runs | last | (.pending_idle // 0) + (.pending_capped // 0)) // "-")",
      "",
      "Model calls (\($calls | length) ok)",
      "  total ms         median \($calls | map(.total_ms) | pct(0.5) | r1)   p95 \($calls | map(.total_ms) | pct(0.95) | r1)",
      "  load ms          median \($calls | map(.load_ms) | pct(0.5) | r1)",
      "  tokens/s         median \($calls | map(.tok_per_s) | pct(0.5) | r1)",
      "  keywords kept    \(([$calls[] | .grounded // 0] | add // 0))/\(([$calls[] | .keywords // 0] | add // 0)) of raw",
      "",
      "Picker search (\($searches | length) keystrokes with a query)",
      "  title ms         median \([$searches[] | select(.kind == "title") | .ms] | pct(0.5) | r1)   p95 \([$searches[] | select(.kind == "title") | .ms] | pct(0.95) | r1)",
      "  body ms          median \([$searches[] | select(.kind == "body") | .ms] | pct(0.5) | r1)   p95 \([$searches[] | select(.kind == "body") | .ms] | pct(0.95) | r1)",
      "",
      "Picker list build (\($lists | length) builds)",
      "  ms               median \($lists | map(.ms) | pct(0.5) | r1)   p95 \($lists | map(.ms) | pct(0.95) | r1)"
  ' "$METRICS_FILE"
}

eval_set() {
  [ -f "$EVAL_FILE" ] || { echo "no test set: $EVAL_FILE" >&2; return 1; }
  local tmp kind query sid out rank ms t0 t1 n=0 hit1=0 hit5=0 mrr_sum=0 miss=0
  tmp="$(mktemp -d)"
  printf 'title\n' > "$tmp/title"; printf 'all\n' > "$tmp/scope"; printf 'all\n' > "$tmp/agent"
  printf 'ALL' > "$tmp/mode"; : > "$tmp/query"
  export PICKER_MODE_FILE="$tmp/mode" PICKER_SCOPE_FILE="$tmp/scope" PICKER_AGENT_FILE="$tmp/agent"
  export PICKER_SEARCH_FILE="$tmp/title" PICKER_QUERY_FILE="$tmp/query" PICKER_OPEN_SESSION=eval

  printf '%-6s %-28s %-6s %s\n' KIND QUERY RANK MS
  while IFS="$(printf '\t')" read -r kind query sid; do
    case "$kind" in ''|'#'*) continue ;; esac
    printf '%s' "$kind" > "$tmp/title"
    t0="$(now_ms)"
    out="$("$SCRIPT_DIR/agent-chats.sh" --search "$query")"
    t1="$(now_ms)"
    ms=$((t1 - t0))
    rank="$(printf '%s\n' "$out" | awk -F'\t' -v s="$sid" '$4 == s { print NR; exit }')"
    n=$((n + 1))
    if [ -z "$rank" ]; then miss=$((miss + 1)); rank="-"
    else
      [ "$rank" -le 1 ] && hit1=$((hit1 + 1))
      [ "$rank" -le 5 ] && hit5=$((hit5 + 1))
      mrr_sum="$(awk -v s="$mrr_sum" -v r="$rank" 'BEGIN { printf "%.4f", s + 1 / r }')"
    fi
    printf '%-6s %-28s %-6s %s\n' "$kind" "$query" "$rank" "$ms"
  done < "$EVAL_FILE"
  rm -rf "$tmp"

  [ "$n" -gt 0 ] || { echo "no queries in $EVAL_FILE"; return 0; }
  awk -v n="$n" -v h1="$hit1" -v h5="$hit5" -v m="$mrr_sum" -v x="$miss" 'BEGIN {
    printf "\nqueries %d  hit@1 %.0f%%  hit@5 %.0f%%  MRR %.2f  not found %d\n", n, 100 * h1 / n, 100 * h5 / n, m / n, x
  }'
}

case "${1:-report}" in
  report) report "${2:-20}" ;;
  eval) eval_set ;;
  *) echo "usage: agent-metrics.sh report [RUNS] | eval" >&2; exit 1 ;;
esac
