"""The Chat tab on a language model provider (0.20.0 for a local model, 0.24.0 for every provider of CONTRACTS.md C2):
the provider chosen in Preferences, Agents, Providers answers, with FormShot's curated tools as its functions.

The loop sends the conversation and the tools in the provider's own format (providers.Conversation: chat completions,
OpenCode's responses, or Anthropic's messages), runs each tool call through the MCP route as the Chat tab's own tool
(the person typed the request in the window), sends the results back, and stops when the model answers in words or
after MAX_STEPS rounds. It publishes the same chat events as Claude Code, so the Chat pane shows a provider's answer
the way it shows Claude's."""

from __future__ import annotations

import asyncio
import json
import time
from typing import Any, Callable

from app.agent import providers

AGENT = "local-model"
MAX_STEPS = 12
RESULT_LIMIT = 6000
SYSTEM = ("You are the assistant inside FormShot, a 3D product renderer, answering in its Chat tab. Use the tools to look at "
          "and change the open scene: read it first, then change it, then say in a few short sentences what you changed, in a "
          "product photographer's words. Never invent ids: take them from the tools' answers. If a tool fails, read its message "
          "and try again differently or say what stopped you.")


def chosen() -> bool:
    return providers.load()[1]["enabled"]


def active() -> dict:
    data, _ = providers.load()
    found = providers.find(data)
    if found is None:
        raise providers.ProviderError("No provider is chosen; choose one in Preferences, Agents, Providers.")
    return found


def tools() -> list[dict]:
    from app.mcptools import curated

    return [{"name": t.name, "description": t.description, "schema": t.schema("full")} for t in curated.available("full")]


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
    started = time.time()
    steps = 0
    model = ""
    try:
        p = active()
        model = p.get("model") or ""
        usage["model"] = model
        talk = providers.Conversation(p, SYSTEM, history(earlier), text, tools())
        while steps < MAX_STEPS and not stopped():
            steps += 1
            words, calls, used = talk.step()
            usage["input"] += int(used.get("input") or 0)
            usage["output"] += int(used.get("output") or 0)
            usage["context"] = int(used.get("input") or usage["context"])
            publish("usage", context=usage["context"], window=usage["window"], output=usage["output"], model=model,
                    session={k: usage[k] for k in ("input", "output", "costUsd")})
            if words.strip():
                reply["parts"].append({"kind": "text", "text": words})
                publish("delta", text=words)
            if not calls:
                break
            results: list[tuple[dict, str]] = []
            for c in calls:
                cid, name, args = str(c["id"]), str(c["name"]), c["args"] if isinstance(c["args"], dict) else {}
                part: dict[str, Any] = {"kind": "tool", "id": cid, "name": name, "input": json.dumps(args)[:160], "photos": [], "status": "running"}
                reply["parts"].append(part)
                publish("tool", **{k: part[k] for k in ("id", "name", "input", "photos")})
                result, failed = _call(name, args)
                part["status"] = "error" if failed else "done"
                publish("toolDone", id=cid, status=part["status"], images=[])
                results.append((c, result))
            talk.answer(results)
        if steps >= MAX_STEPS and not any(p.get("kind") == "text" for p in reply["parts"][-1:]):
            note = f"Stopped after {MAX_STEPS} rounds of tools; ask again to go on."
            reply["parts"].append({"kind": "text", "text": note})
            publish("delta", text=note)
    except providers.ProviderError as error:
        reply["error"] = str(error)
    reply["meta"] = {"seconds": round(time.time() - started, 1), "turns": steps, "costUsd": 0, "model": model, "local": True}
