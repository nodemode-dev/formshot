"""The Chat tab on a local model (0.20.0): any OpenAI-compatible server on this computer (Ollama, LM Studio, llama.cpp)
answers, with FormShot's curated tools as its functions.

The loop sends the conversation and the tools to `<address>/chat/completions`, runs each tool call through the MCP route
as the Chat tab's own tool (the person typed the request in the window), sends the results back, and stops when the
model answers in words or after MAX_STEPS rounds. It publishes the same chat events as Claude Code, so the Chat pane
shows a local answer the way it shows Claude's."""

from __future__ import annotations

import asyncio
import json
import time
import urllib.error
import urllib.request
from typing import Any, Callable

from app import keys
from app.agent import config

DEFAULT_URL = "http://127.0.0.1:11434/v1"
DEFAULT_MODEL = "qwen2.5:7b-instruct"
AGENT = "local-model"
MAX_STEPS = 12
TIMEOUT = 600
RESULT_LIMIT = 6000
SYSTEM = ("You are the assistant inside FormShot, a 3D product renderer, answering in its Chat tab. Use the tools to look at "
          "and change the open scene: read it first, then change it, then say in a few short sentences what you changed, in a "
          "product photographer's words. Never invent ids: take them from the tools' answers. If a tool fails, read its message "
          "and try again differently or say what stopped you.")


def settings() -> tuple[str, str, str]:
    prefs = config.load_prefs()
    url = str(prefs.get("localModelUrl") or "").strip().rstrip("/") or DEFAULT_URL
    model = str(prefs.get("localModel") or "").strip() or DEFAULT_MODEL
    try:
        key = keys.get("provider:local") or ""
    except keys.SecretsError as error:
        raise RuntimeError(f"The local model's saved key cannot be opened: {error}") from None
    return url, model, key


def chosen() -> bool:
    return str(config.load_prefs().get("chatEngine") or "") == "local"


def unreachable(url: str, error: Exception) -> str:
    return (f"Could not reach the local model at {url} ({error}). Start the server (for Ollama: ollama serve, then ollama pull "
            f"{DEFAULT_MODEL}), or set its address and model in Preferences > Agents.")


def _post(url: str, body: dict, key: str) -> dict:
    headers = {"Content-Type": "application/json"}
    if key:
        headers["Authorization"] = f"Bearer {key}"
    req = urllib.request.Request(url, data=json.dumps(body).encode("utf-8"), method="POST", headers=headers)
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open(req, timeout=TIMEOUT) as r:
        return json.loads(r.read().decode("utf-8"))


def tools() -> list[dict]:
    from app.mcptools import curated

    return [{"type": "function", "function": {"name": t.name, "description": t.description, "parameters": t.schema("full")}}
            for t in curated.available("full")]


def history(messages: list[dict]) -> list[dict]:
    out: list[dict] = []
    for m in messages:
        if m.get("role") == "user" and m.get("text"):
            out.append({"role": "user", "content": str(m["text"])})
        elif m.get("role") == "assistant":
            text = "".join(p.get("text", "") for p in m.get("parts") or [] if p.get("kind") == "text").strip()
            if text:
                out.append({"role": "assistant", "content": text})
    return out[-40:]


def _call(name: str, args: dict) -> tuple[str, bool]:
    from app.routers import mcp

    reply = asyncio.run(mcp.call_tool(name, args, True, AGENT))
    texts = [c.get("text", "") for c in reply.get("content") or [] if isinstance(c, dict) and c.get("type") == "text"]
    if any(isinstance(c, dict) and c.get("type") == "image" for c in reply.get("content") or []):
        texts.append("(a picture was made; the person sees it in FormShot)")
    text = "\n".join(texts)
    if len(text) > RESULT_LIMIT:
        text = text[:RESULT_LIMIT] + " ...(cut)"
    return text, bool(reply.get("isError"))


def run(text: str, earlier: list[dict], reply: dict, usage: dict, publish: Callable[..., None], stopped: Callable[[], bool]) -> None:
    """Answers one message into `reply` (parts, error, meta), publishing delta, tool, toolDone and usage events."""
    url, model, key = settings()
    usage["model"] = model
    messages: list[dict[str, Any]] = [{"role": "system", "content": SYSTEM}, *history(earlier), {"role": "user", "content": text}]
    offered = tools()
    started = time.time()
    steps = 0
    try:
        while steps < MAX_STEPS and not stopped():
            steps += 1
            try:
                out = _post(f"{url}/chat/completions", {"model": model, "messages": messages, "tools": offered, "tool_choice": "auto", "stream": False}, key)
            except urllib.error.HTTPError as error:
                detail = error.read().decode("utf-8", "replace")[:300]
                raise RuntimeError(f"The local model at {url} answered {error.code}: {detail}") from error
            except (urllib.error.URLError, OSError) as error:
                raise RuntimeError(unreachable(url, error)) from error
            u = out.get("usage") or {}
            usage["input"] += int(u.get("prompt_tokens") or 0)
            usage["output"] += int(u.get("completion_tokens") or 0)
            usage["context"] = int(u.get("prompt_tokens") or usage["context"])
            publish("usage", context=usage["context"], window=usage["window"], output=usage["output"], model=model,
                    session={k: usage[k] for k in ("input", "output", "costUsd")})
            msg = ((out.get("choices") or [{}])[0] or {}).get("message") or {}
            words = str(msg.get("content") or "")
            if words.strip():
                reply["parts"].append({"kind": "text", "text": words})
                publish("delta", text=words)
            calls = msg.get("tool_calls") or []
            if not calls:
                break
            messages.append({"role": "assistant", "content": words, "tool_calls": calls})
            for c in calls:
                fn = c.get("function") or {}
                name = str(fn.get("name") or "")
                try:
                    args = json.loads(fn.get("arguments") or "{}") if isinstance(fn.get("arguments"), str) else (fn.get("arguments") or {})
                except ValueError:
                    args = {}
                cid = str(c.get("id") or f"call-{steps}-{name}")
                part = {"kind": "tool", "id": cid, "name": name, "input": json.dumps(args)[:160], "photos": [], "status": "running"}
                reply["parts"].append(part)
                publish("tool", **{k: part[k] for k in ("id", "name", "input", "photos")})
                result, failed = _call(name, args if isinstance(args, dict) else {})
                part["status"] = "error" if failed else "done"
                publish("toolDone", id=cid, status=part["status"], images=[])
                messages.append({"role": "tool", "tool_call_id": cid, "content": result})
        if steps >= MAX_STEPS and not any(p.get("kind") == "text" for p in reply["parts"][-1:]):
            note = f"Stopped after {MAX_STEPS} rounds of tools; ask again to go on."
            reply["parts"].append({"kind": "text", "text": note})
            publish("delta", text=note)
    except RuntimeError as error:
        reply["error"] = str(error)
    reply["meta"] = {"seconds": round(time.time() - started, 1), "turns": steps, "costUsd": 0, "model": model, "local": True}
