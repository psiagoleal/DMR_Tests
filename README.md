# DMR Test — Experimentos com modelos de IA (DMR, llama.cpp, vLLM e TGI)

Repositório de testes para rodar e comparar modelos de linguagem localmente usando:
- Docker Models Runner (DMR) como gateway OpenAI-compatible para múltiplas engines;
- Backends/engines: llama.cpp, vLLM e Hugging Face TGI (Text Generation Inference).

A ideia é validar pipelines locais que expõem API no padrão OpenAI, facilitando clientes e ferramentas.

## Estrutura

- Scripts de engines:
  - vLLM: [scripts/start_vllm.sh](scripts/start_vllm.sh)
  - TGI: [scripts/start_tgi.sh](scripts/start_tgi.sh)
- Testes/clients:
  - OpenAI client (vLLM): [client/test_vllm.py](client/test_vllm.py)
  - Teste rápido via DMR (llama.cpp): [test_dmr.sh](test_dmr.sh)
- MCP server (ferramentas web):
  - Servidor: [mcp/web_tools_server.py](mcp/web_tools_server.py)
  - Config do Inspector: [mcp/inspector.config.json](mcp/inspector.config.json)
  - Dependências: [mcp/pyproject.toml](mcp/pyproject.toml), [requirements.txt](requirements.txt)
- Configuração do Continue (IDE):
  - Agentes e modelos apontando para DMR/vLLM: [.continue/agents/new-config.yaml](.continue/agents/new-config.yaml)

## Pré‑requisitos

- Docker com suporte a GPU (NVIDIA Container Toolkit).
- Python 3.12+ para o MCP server.
- curl e jq (para [test_dmr.sh](test_dmr.sh)).
- Tokens opcionais:
  - `HUGGING_FACE_HUB_TOKEN` para baixar modelos do HF (vLLM/TGI).
  - `TAVILY_API_KEY` para a tool `tavily_search` no MCP.

## Como iniciar

### vLLM (OpenAI API em :8000)
Use o script para subir a imagem oficial com GPU:
```bash
# exemplo com modelo TinyLlama na porta 8000
./scripts/start_vllm.sh

# escolher modelo e porta
./scripts/start_vllm.sh -m "meta-llama/Meta-Llama-3.1-8B-Instruct" -p 8001
```
O script mapeia um volume de cache e encaminha `HUGGING_FACE_HUB_TOKEN` se estiver no ambiente. Veja [scripts/start_vllm.sh](scripts/start_vllm.sh).

Teste rápido com o client Python (aponta para http://localhost:8000/v1):
```bash
python -m venv .venv && source .venv/bin/activate  # Windows: .venv\Scripts\activate
pip install -r requirements.txt
python client/test_vllm.py
```

### TGI (HF Inference em :8000→:80 no container)
```bash
# requer HUGGING_FACE_HUB_TOKEN no ambiente
./scripts/start_tgi.sh
```
O script usa `Qwen/Qwen3-4B-Thinking-2507` como exemplo. Ajuste conforme necessário em [scripts/start_tgi.sh](scripts/start_tgi.sh).

### DMR + llama.cpp (gateway OpenAI em :12434)
Assumindo um DMR em execução com engine llama.cpp exposta em:
```
http://<host>:12434/engines/llama.cpp/v1/chat/completions
```
Use o teste shell:
```bash
# mensagem simples
./test_dmr.sh -m "Ping"

# escolhendo modelo, host e porta
./test_dmr.sh -o "ai/qwen3:0.6B-F16" -H localhost -p 12434 -m "Olá. Tudo bem?"

# modo “lento” (plan → execute → review)
./test_dmr.sh -S -m "Crie um resumo de 5 bullets sobre Rust"
```
No WSL, é possível usar `-H windows` para resolver o IP do host automaticamente. Detalhes em [test_dmr.sh](test_dmr.sh).

## MCP Server (ferramentas web)

Servidor MCP com duas tools:
- `tavily_search(query, max_results?)`
- `http_get(url)`

Instalação e execução:
```bash
python -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
# defina TAVILY_API_KEY se quiser usar a busca
export TAVILY_API_KEY="seu_token"
python mcp/web_tools_server.py
```
Integração com o Inspector/IDE:
- VS Code Continue: veja [.continue/agents/new-config.yaml](.continue/agents/new-config.yaml).
- MCP Inspector: veja [mcp/inspector.config.json](mcp/inspector.config.json).

Código das tools em [mcp/web_tools_server.py](mcp/web_tools_server.py).

## Variáveis de ambiente úteis

- `HUGGING_FACE_HUB_TOKEN` — acesso a modelos privados/larges no HF (vLLM/TGI).
- `TAVILY_API_KEY` — necessário para `tavily_search`.
- `OPEN_AI_KEY` — opcional para clientes OpenAI locais (valor dummy costuma bastar).

## Dicas e resolução de problemas

- GPU/WSL: confirme `--gpus all` e drivers NVIDIA. Em WSL2, habilite CUDA no host.
- Portas: altere com `-p` nos scripts ou use portas livres para evitar conflitos.
- Cache de modelos: vLLM usa volume `vllm-cache`; TGI usa `.cache/huggingface` mapeado.

## 📄 Licença

MIT

---
## Apoie

**Feito com ❤️ por Iago Leal** | [☕ Apoie o criador]

Se este projeto ajudou você, considere apoiar:

- Buy Me a Coffee: https://buymeacoffee.com/psiagoleal

<a href="https://buymeacoffee.com/psiagoleal" target="_blank" rel="noopener">
  <img src="https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png" alt="Buy Me A Coffee" height="41" width="174" />
</a>