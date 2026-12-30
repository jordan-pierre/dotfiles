#!/usr/bin/env bash

set -Eeuo pipefail

MODEL_CODE="qwen3.6:27b-q4_K_M"
MODEL_FAST="qwen3.6:35b-a3b-q4_K_M"

ALIAS_CODE="qwen36-code"
ALIAS_FAST="qwen36-fast"
ALIAS_LONG="qwen36-long"

MODELFILE_DIR="${HOME}/.config/ollama/modelfiles"

log() {
  printf '\n\033[1;34m==>\033[0m %s\n' "$1"
}

error() {
  printf '\n\033[1;31mError:\033[0m %s\n' "$1" >&2
  exit 1
}

command -v ollama >/dev/null 2>&1 ||
  error "Ollama is not installed. Run: brew install --cask ollama"

# The Ollama macOS app normally manages the local server.
if ! curl --silent --fail --max-time 2 \
  http://localhost:11434/api/version >/dev/null 2>&1; then
  log "Starting Ollama"
  open -a Ollama

  printf "Waiting for the Ollama server"
  for _ in $(seq 1 30); do
    if curl --silent --fail --max-time 2 \
      http://localhost:11434/api/version >/dev/null 2>&1; then
      printf '\n'
      break
    fi

    printf "."
    sleep 1
  done

  if ! curl --silent --fail --max-time 2 \
    http://localhost:11434/api/version >/dev/null 2>&1; then
    printf '\n'
    error "Ollama did not start. Open Ollama.app and rerun this script."
  fi
fi

mkdir -p "${MODELFILE_DIR}"

log "Pulling ${MODEL_CODE}"
ollama pull "${MODEL_CODE}"

log "Pulling ${MODEL_FAST}"
ollama pull "${MODEL_FAST}"

log "Creating ${ALIAS_CODE}"

cat >"${MODELFILE_DIR}/${ALIAS_CODE}.Modelfile" <<EOF
FROM ${MODEL_CODE}

PARAMETER num_ctx 65536
PARAMETER temperature 0.2
PARAMETER top_p 0.9
PARAMETER repeat_penalty 1.05
EOF

ollama create "${ALIAS_CODE}" \
  -f "${MODELFILE_DIR}/${ALIAS_CODE}.Modelfile"

log "Creating ${ALIAS_FAST}"

cat >"${MODELFILE_DIR}/${ALIAS_FAST}.Modelfile" <<EOF
FROM ${MODEL_FAST}

PARAMETER num_ctx 65536
PARAMETER temperature 0.2
PARAMETER top_p 0.9
PARAMETER repeat_penalty 1.05
EOF

ollama create "${ALIAS_FAST}" \
  -f "${MODELFILE_DIR}/${ALIAS_FAST}.Modelfile"

log "Creating ${ALIAS_LONG}"

cat >"${MODELFILE_DIR}/${ALIAS_LONG}.Modelfile" <<EOF
FROM ${MODEL_CODE}

PARAMETER num_ctx 131072
PARAMETER temperature 0.2
PARAMETER top_p 0.9
PARAMETER repeat_penalty 1.05
EOF

ollama create "${ALIAS_LONG}" \
  -f "${MODELFILE_DIR}/${ALIAS_LONG}.Modelfile"

log "Installed models and aliases"
ollama list

cat <<EOF

Aliases created:

  ${ALIAS_CODE}
    Dense 27B model
    64K context
    Default for coding, planning, and analysis

  ${ALIAS_FAST}
    35B-A3B mixture-of-experts model
    64K context
    Faster option for routine coding tasks

  ${ALIAS_LONG}
    Dense 27B model
    128K context
    Use for large repositories or long sessions

Test them with:

  ollama run ${ALIAS_CODE}
  ollama run ${ALIAS_FAST}
  ollama run ${ALIAS_LONG}

Inspect an alias with:

  ollama show --modelfile ${ALIAS_CODE}

EOF
