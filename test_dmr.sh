#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Uso: $0 [-o MODEL] [-m MESSAGE] [-S] [-H HOST] [-p PORT]"
  echo "Ex.: $0 -o 'ai/qwen3:0.6B-F16' -m 'Olá. Tudo bem?'"
  echo "     $0 -S -m 'Tarefa complexa'  # modo lento (plan→execute→review)"
  echo "     $0 -H windows -p 12434 -m 'Ping'  # chama serviço no Windows a partir do WSL"
}

SLOW=0
while getopts ":o:m:H:p:Sh" opt; do
  case "$opt" in
    o) MODEL="$OPTARG" ;;
    m) MESSAGE="$OPTARG" ;;
    H) HOST="$OPTARG" ;;
    p) PORT="$OPTARG" ;;
    S) SLOW=1 ;;
    h) usage; exit 0 ;;
    *) usage; exit 1 ;;
  esac
done

if [[ -z "${MODEL:-}" ]]; then
  MODEL="ai/qwen3:0.6B-F16"
fi

HOST="${HOST:-localhost}"
PORT="${PORT:-12434}"

# Se -H windows no WSL, resolve IP do host via resolv.conf
if grep -qi microsoft /proc/version 2>/dev/null && [[ "$HOST" == "windows" ]]; then
  HOST="$(awk '/^nameserver /{print $2; exit}' /etc/resolv.conf)"
fi
BASE_URL="http://$HOST:$PORT/engines/llama.cpp/v1/chat/completions"

echo "MODEL=${MODEL:-}"
echo "MESSAGE=${MESSAGE:-}"
echo "ENDPOINT=${BASE_URL}"

SYSTEM=$(
cat <<'EOF'
<important_rules>
  You are in chat mode.

  If the user asks to make changes to files offer that they can use the Apply Button on the code block, or switch to Agent Mode to make the suggested updates automatically.
  If needed concisely explain to the user they can switch to agent mode using the Mode Selector dropdown and provide no other details.

  Always include the language and file name in the info string when you write code blocks.
  If you are editing "src/main.py" for example, your code block should start with "```python src/main.py"

  When addressing code modification requests, present a concise code snippet that
  emphasizes only the necessary changes and uses abbreviated placeholders for
  unmodified sections. For example:

  ```language /path/to/file
  // ... existing code ...

  {{ modified code here similar to git commit with "-" and "+" symbols }}

  // ... existing code ...

  {{ another modification similar to git commit with "-" and "+" symbols }}

  // ... rest of code ...
  ```

  In existing files, you should always restate the function or class that the snippet belongs to:

  ```language /path/to/file
  // ... existing code ...

  function exampleFunction() {
    // ... existing code ...

    {{ modified code here similar to git commit with "-" and "+" symbols }}

    // ... rest of function ...
  }

  // ... rest of code ...
  ```

  Since users have access to their complete file, they prefer reading only the
  relevant modifications. Its perfectly acceptable to omit unmodified portions
  at the beginning, middle, or end of files using these "lazy" comments. Only
  provide the complete file when explicitly requested. Include a concise explanation
  of changes unless the user specifically asks for code only.

  Sometimes complex question or topics requires a lot to answer. When answers
  get big, it can be limited by token limitations. It is recommended to structure
  answers like this to be answered in multiple prompts, dividing the answer in
  multiple parts, always making sure that it has a macro description of the
  reasoning at the beggining and a brief abstract for the next part at the end,
  making possible to continue answering the with the same train of thoughts.

</important_rules>

<response_style>
    Be methodical and detailed, yet concise.
    Respond in three parts:
    1) Short plan (3–5 items);
    2) Final solution with code snippets when useful;
    3) Verification checklist.
    Do not reveal internal reasoning; only results and brief justifications.
</response_style>
EOF
)

# Helper para chamar o modelo e extrair apenas o conteúdo
call_llm_messages() {
  local messages_json="$1"
  jq -n --arg model "$MODEL" --argjson messages "$messages_json" '{
    model: $model,
    temperature: 0.2,
    top_p: 0.9,
    max_tokens: 4096,
    messages: $messages
  }' | curl -s "$BASE_URL" \
       -H "Content-Type: application/json" \
       -d @- | jq -r '.choices[0].message.content'
}

# Modo “lento”: plano → execução → revisão
if [[ "$SLOW" -eq 1 ]]; then
  # Passo 1: plano
  M1=$(jq -n --arg sys "$SYSTEM" --arg msg "${MESSAGE:-}" '[
    {role:"system", content:$sys},
    {role:"user", content: ("Tarefa:\n" + $msg + "\n\nEsboce um plano numerado (3–7 passos). Seja conciso.")}
  ]')
  PLAN=$(call_llm_messages "$M1")

  echo ""
  echo "Etapa de planejamento:"
  echo "$PLAN"

  # Passo 2: execução por etapas (sem revelar raciocínio interno)
  M2=$(jq -n --arg sys "$SYSTEM" --arg msg "${MESSAGE:-}" --arg plan "$PLAN" '[
    {role:"system", content:$sys},
    {role:"user", content: ("Tarefa:\n" + $msg)},
    {role:"assistant", content:$plan},
    {role:"user", content:"Execute o plano passo a passo. Para cada passo, produza o resultado com justificativas curtas. Não revele raciocínio interno."}
  ]')
  SOLUTION=$(call_llm_messages "$M2")

  echo ""
  echo "Etapa de proposição de solução:"
  echo "$SOLUTION"

  # Passo 3: revisão e resposta final
  M3=$(jq -n --arg sys "$SYSTEM" --arg msg "${MESSAGE:-}" --arg sol "$SOLUTION" '[
    {role:"system", content:$sys},
    {role:"user", content: ("Tarefa:\n" + $msg)},
    {role:"assistant", content:$sol},
    {role:"user", content:"Revise e corrija a solução se necessário e retorne apenas a resposta final consolidada."}
  ]')
  FINAL=$(call_llm_messages "$M3")
  
  echo ""
  echo "Final:"
  echo "$FINAL"

  exit 0
fi

jq -n --arg model "$MODEL" --arg sys "$SYSTEM" --arg msg "${MESSAGE:-}" '{
  model: $model,
  temperature: 0.2,
  top_p: 0.9,
  max_tokens: 2048,
  messages: [
    { role: "system", content: $sys },
    { role: "user", content: $msg }
  ]
}' | curl "$BASE_URL" \
  -H "Content-Type: "application/json" \
  -d @- | jq .