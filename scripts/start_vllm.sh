#!/usr/bin/env bash
set -euo pipefail

MODEL="TinyLlama/TinyLlama-1.1B-Chat-v1.0"
PORT="8000"
IMAGE="vllm/vllm-openai:latest"
CONTAINER_NAME="vllm"

usage() {
  echo "Uso: $0 [-m MODEL] [-p PORT]"
  echo "Ex.: $0 -m 'meta-llama/Meta-Llama-3.1-8B-Instruct' -p 8001"
}

while getopts ":m:p:h" opt; do
  case "$opt" in
    m) MODEL="$OPTARG" ;;
    p) PORT="$OPTARG" ;;
    h) usage; exit 0 ;;
    *) usage; exit 1 ;;
  esac
done

# Opcional: use variável de ambiente HUGGING_FACE_HUB_TOKEN já exportada
HF_TOKEN="${HUGGING_FACE_HUB_TOKEN:-}"

echo ">> Pulling image: ${IMAGE}"
docker pull "${IMAGE}"

RUN_ARGS=(
  --rm
  --gpus all
  -p "${PORT}:8000"
  -v vllm-cache:/root/.cache
  --name "${CONTAINER_NAME}"
)

# Evita problemas de TTY no Git Bash (não usando -it)
if [[ -n "$HF_TOKEN" ]]; then
  # Corrigido: enviar a env correta para dentro do container
  RUN_ARGS+=( -e "HUGGING_FACE_HUB_TOKEN=${HF_TOKEN}" )
fi

echo ">> Starting vLLM on :${PORT} with model: ${MODEL}"
exec docker run "${RUN_ARGS[@]}" \
  "${IMAGE}" \
  --model "${MODEL}" \
  --max-model-len 4096