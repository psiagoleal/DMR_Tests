#!/usr/bin/env python
# -*- coding: utf-8 -*-

import os
import dotenv
import json
import asyncio
import logging
from typing import List, Any, Dict

import aiohttp
import inspect

from mcp.server import Server
from mcp.server.stdio import stdio_server
from mcp.types import Tool, TextContent, Content

# Importante: não escrever em stdout (quebra o transporte stdio do MCP).
logging.basicConfig(level=logging.INFO)
log = logging.getLogger("web-tools-mcp")

server = Server("web-tools")

TAVILY_ENDPOINT = "https://api.tavily.com/search"
MAX_FETCH_BYTES = 500_000  # ~500KB

# Definições das ferramentas (JSON Schema)
TOOLS: List[Tool] = [
    Tool(
        name="tavily_search",
        description="Busca na web via Tavily e retorna JSON com resultados e fontes.",
        inputSchema={
            "type": "object",
            "properties": {
                "query": {"type": "string", "description": "Consulta de busca"},
                "max_results": {
                    "type": "integer",
                    "description": "Quantidade de resultados (1-10)",
                    "minimum": 1,
                    "maximum": 10,
                    "default": 5,
                },
            },
            "required": ["query"],
            "additionalProperties": False,
        },
    ),
    Tool(
        name="http_get",
        description="Faz download de conteúdo de uma URL (HTML/texto).",
        inputSchema={
            "type": "object",
            "properties": {
                "url": {"type": "string", "description": "URL para baixar"},
            },
            "required": ["url"],
            "additionalProperties": False,
        },
    ),
]


@server.list_tools()
async def list_tools() -> List[Tool]:
    return TOOLS


async def _run_tavily_search(args: Dict[str, Any]) -> List[Content]:
    dotenv.load_dotenv(dotenv.find_dotenv(), override=False)
    api_key = os.getenv("TAVILY_API_KEY")
    if not api_key:
        return [TextContent(type="text", text="Erro: defina TAVILY_API_KEY no ambiente.")]

    query = str(args.get("query", "")).strip()
    max_results = int(args.get("max_results", 5))
    max_results = max(1, min(max_results, 10))

    if not query:
        return [TextContent(type="text", text="Erro: 'query' é obrigatório.")]

    payload = {
        "api_key": api_key,
        "query": query,
        "max_results": max_results,
        "include_answer": True,
        "search_depth": "advanced",
    }

    try:
        async with aiohttp.ClientSession() as session:
            async with session.post(TAVILY_ENDPOINT, json=payload, timeout=60) as resp:
                resp.raise_for_status()
                data = await resp.json()
                return [TextContent(type="text", text=json.dumps(data, ensure_ascii=False))]
    except Exception as e:
        log.exception("Falha no tavily_search")
        return [TextContent(type="text", text=f"Erro Tavily: {e}")]


async def _run_http_get(args: Dict[str, Any]) -> List[Content]:
    url = str(args.get("url", "")).strip()
    if not url:
        return [TextContent(type="text", text="Erro: 'url' é obrigatório.")]

    try:
        async with aiohttp.ClientSession() as session:
            async with session.get(url, timeout=60) as resp:
                resp.raise_for_status()
                ctype = resp.headers.get("Content-Type", "").lower()
                is_text = any(t in ctype for t in ["text/", "json", "xml", "html"])
                if is_text:
                    text = await resp.text()
                    if len(text.encode("utf-8")) > MAX_FETCH_BYTES:
                        approx_chars = MAX_FETCH_BYTES // 2
                        text = text[:approx_chars] + "\n\n[Truncado por limite de tamanho]"
                    return [TextContent(type="text", text=text)]
                else:
                    return [TextContent(type="text", text=f"Conteúdo não-textual (Content-Type: {ctype}).")]
    except Exception as e:
        log.exception("Falha no http_get")
        return [TextContent(type="text", text=f"Erro HTTP GET: {e}")]


@server.call_tool()
async def call_tool(name: str, arguments: Dict[str, Any]) -> List[Content]:
    if name == "tavily_search":
        return await _run_tavily_search(arguments or {})
    if name == "http_get":
        return await _run_http_get(arguments or {})
    return [TextContent(type="text", text=f"Tool desconhecida: {name}")]


async def main() -> None:
    async with stdio_server() as (read, write):
        # Compat com versões antigas/novas do SDK:
        try:
            sig = inspect.signature(server.run)
            if len(sig.parameters) >= 3:
                # Tenta usar helpers se existirem; senão envia dict vazio
                create_opts = getattr(server, "create_initialization_options", None)
                default_opts = getattr(server, "default_initialization_options", None)
                init_opts = {}
                if callable(create_opts):
                    init_opts = create_opts()
                elif callable(default_opts):
                    init_opts = default_opts()
                await server.run(read, write, init_opts)
            else:
                await server.run(read, write)
        except Exception:
            log.exception("Falha ao iniciar o servidor MCP")
            raise

if __name__ == "__main__":
    asyncio.run(main())