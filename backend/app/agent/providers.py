"""Language model providers (CONTRACTS.md C2): the presets, your own OpenAI-compatible providers, their keys and the
three wire formats the Chat tab speaks to them.

The setting lives in prefs.json as `providers` ({active, list}) and `assistant` ({enabled}). Keys are never in it: each
entry's key_ref names its key in the shared key store (app/keys.py). FormShot's Chat tab had a local model path before
(chatEngine "local", localModelUrl, localModel); on first read that becomes your own provider "Local model" (id
local, whose key provider:local keys.py already sealed) and `assistant.enabled`."""

from __future__ import annotations

import json
import re
import urllib.error
import urllib.parse
import urllib.request
from dataclasses import dataclass

from app import __version__, keys
from app.agent import config

ANTHROPIC_VERSION = "2023-06-01"
MAX_TOKENS = 4096
PLAIN_ID = re.compile(r"^[A-Za-z0-9-]{1,48}$")
OPENCODE_LEGACY = "https://opencode.ai/zen/v1"
OPENCODE_MODELS = "https://opencode.ai/inference/v1/models"
OPENCODE_MESSAGES = "https://opencode.ai/inference/anthropic/v1/messages"
LEGACY_URL = "http://127.0.0.1:11434/v1"
LEGACY_MODEL = "qwen2.5:7b-instruct"
LEGACY_PREFS = ("chatEngine", "localModelUrl", "localModel")


@dataclass(frozen=True)
class Preset:
    id: str
    name: str
    base_url: str
    local: bool


PRESETS = (
    Preset("opencode-zen", "OpenCode", "https://opencode.ai/inference/openai/v1", False),
    Preset("opencode-go", "OpenCode Go", "https://opencode.ai/zen/go/v1", False),
    Preset("anthropic", "Anthropic", "https://api.anthropic.com/v1", False),
    Preset("openai", "OpenAI", "https://api.openai.com/v1", False),
    Preset("xai", "xAI", "https://api.x.ai/v1", False),
    Preset("google", "Google", "https://generativelanguage.googleapis.com/v1beta/openai", False),
    Preset("openrouter", "OpenRouter", "https://openrouter.ai/api/v1", False),
    Preset("ollama", "Ollama", "http://127.0.0.1:11434/v1", True),
    Preset("lmstudio", "LM Studio", "http://127.0.0.1:1234/v1", True),
)


class ProviderError(RuntimeError):
    pass


class _NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, *args, **kwargs):
        return None


def preset(pid: str) -> Preset | None:
    return next((p for p in PRESETS if p.id == pid), None)


def key_ref(pid: str) -> str:
    return f"provider:{pid}"


def _entry(p: Preset) -> dict:
    return {"id": p.id, "kind": "preset", "name": p.name, "base_url": p.base_url, "model": "", "key_ref": key_ref(p.id)}


def _allowed(base: str, local: bool) -> bool:
    return base.startswith("https://") or (local and base.startswith("http://"))


def _loopback(base: str) -> bool:
    return bool(re.match(r"^http://(127\.0\.0\.1|localhost|\[::1\])(:|/|$)", base))


def _local(p: dict) -> bool:
    known = preset(str(p.get("id")))
    return p.get("kind") == "custom" or bool(known and known.local)


def normalised(raw: object) -> dict:
    data = raw if isinstance(raw, dict) else {}
    seen: list[str] = []
    out: list[dict] = []
    for p in data.get("list") or []:
        if not isinstance(p, dict):
            continue
        pid = str(p.get("id") or "")
        known = preset(pid)
        if not PLAIN_ID.match(pid) or pid in seen or (p.get("kind") != "custom" and not known):
            continue
        seen.append(pid)
        row = {"id": pid, "kind": "custom", "name": str(p.get("name") or "").strip()[:80], "base_url": str(p.get("base_url") or "").strip().rstrip("/"),
               "model": str(p.get("model") or "").strip()[:200], "key_ref": key_ref(pid)}
        if known:
            row["kind"], row["name"] = "preset", known.name
            legacy = pid == "opencode-zen" and row["base_url"] == OPENCODE_LEGACY
            if (not known.local and not legacy) or not row["base_url"]:
                row["base_url"] = known.base_url
        out.append(row)
    out.extend(_entry(p) for p in PRESETS if p.id not in seen)
    active = str(data.get("active") or "")
    return {"active": active if any(p["id"] == active for p in out) else PRESETS[0].id, "list": out}


def _migrated(prefs: dict) -> tuple[dict, bool]:
    url = str(prefs.get("localModelUrl") or "").strip().rstrip("/")
    model = str(prefs.get("localModel") or "").strip()
    local = str(prefs.get("chatEngine") or "") == "local"
    if not (url or model or local):
        return normalised({}), False
    own = {"id": "local", "kind": "custom", "name": "Local model", "base_url": url or LEGACY_URL, "model": model or LEGACY_MODEL}
    return normalised({"active": "local", "list": [own]}), local


def load() -> tuple[dict, dict]:
    prefs = config.load_prefs()
    if isinstance(prefs.get("providers"), dict):
        assistant = prefs.get("assistant") if isinstance(prefs.get("assistant"), dict) else {}
        return normalised(prefs["providers"]), {"enabled": assistant.get("enabled") is True}
    data, enabled = _migrated(prefs)
    config.save_tree("providers", data)
    config.save_tree("assistant", {"enabled": enabled})
    config.drop_prefs(LEGACY_PREFS)
    return data, {"enabled": enabled}


def check(data: dict) -> None:
    for p in data["list"]:
        if p["base_url"] and not _allowed(p["base_url"], _local(p)):
            raise ProviderError(f"{p['name']}'s address must start with https:// (or http:// for a provider on your own computer or network)")
        if p["kind"] == "custom" and not p["name"]:
            raise ProviderError("A provider of your own needs a name.")


def save(raw: object) -> dict:
    data = normalised(raw)
    check(data)
    config.save_tree("providers", data)
    return data


def set_assistant(enabled: bool) -> dict:
    load()
    value = {"enabled": bool(enabled)}
    config.save_tree("assistant", value)
    return value


def find(data: dict, pid: str | None = None) -> dict | None:
    want = pid or data.get("active")
    return next((p for p in data["list"] if p["id"] == want), None)


def where_kept() -> str:
    try:
        said = keys.where()["message"]
    except keys.SecretsError as err:
        return f"Keys cannot be used right now: {err}"
    return f"{said} A key is sent only to the address of its own provider."


def key_set(pid: str, key: str) -> None:
    if not PLAIN_ID.match(pid):
        raise ProviderError(f"{pid!r} is not a provider id.")
    key = key.strip()
    if not key or any(c.isspace() for c in key) or len(key) > 4096:
        raise ProviderError("That does not look like a key.")
    try:
        keys.put(key_ref(pid), key)
    except keys.SecretsError as err:
        raise ProviderError(f"The key was not saved: {err}") from None


def key_clear(pid: str) -> None:
    if not PLAIN_ID.match(pid):
        raise ProviderError(f"{pid!r} is not a provider id.")
    try:
        keys.delete(key_ref(pid))
    except keys.SecretsError as err:
        raise ProviderError(f"The key was not removed: {err}") from None


def _key(pid: str) -> str | None:
    try:
        return keys.get(key_ref(pid))
    except keys.SecretsError as err:
        raise ProviderError(f"The saved key cannot be opened: {err}") from None


def key_views(data: dict) -> list[dict]:
    out = []
    for p in data["list"]:
        try:
            (present, last4), error = keys.summary(key_ref(p["id"])), None
        except keys.SecretsError as err:
            present, last4, error = False, "", f"The saved key cannot be opened: {err}"
        out.append({"id": p["id"], "present": present, "last4": last4 or None, **({"error": error} if error else {})})
    return out


def _request(p: dict, method: str, path: str, body: dict | None = None, timeout: float = 600) -> dict:
    base = p.get("base_url") or ""
    if not base or not _allowed(base, _local(p)):
        raise ProviderError(f"{p['name']} has no usable address; set it in Preferences, Agents, Providers.")
    key = _key(p["id"])
    if key and not base.startswith("https://") and not _loopback(base):
        raise ProviderError(f"FormShot sends {p['name']}'s key only over https or to this device; change the address to https://.")
    headers = {"Content-Type": "application/json", "Accept": "application/json", "User-Agent": f"formshot/{__version__}"}
    if p["id"] == "anthropic" or path.endswith("/messages"):
        headers["anthropic-version"] = ANTHROPIC_VERSION
    if key:
        if p["id"] == "anthropic":
            headers["x-api-key"] = key
        else:
            headers["Authorization"] = f"Bearer {key}"
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(path if path.startswith("https://") else base + path, data=data, method=method, headers=headers)
    opener = urllib.request.build_opener(_NoRedirect, urllib.request.ProxyHandler({})) if _loopback(base) else urllib.request.build_opener(_NoRedirect)
    try:
        with opener.open(req, timeout=timeout) as r:
            text = r.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as exc:
        if 300 <= exc.code < 400:
            host = urllib.parse.urlsplit(urllib.parse.urljoin(exc.url, exc.headers.get("Location") or "")).hostname
            raise ProviderError(f"{p['name']}: the address redirects to {host}; set that address if it is right") from None
        raw = exc.read().decode("utf-8", "replace")
        try:
            parsed = json.loads(raw)
            err = parsed.get("error")
            message = err.get("message") if isinstance(err, dict) else err
        except (ValueError, AttributeError):
            message = None
        said = str(message or raw[:240])
        raise ProviderError(f"{p['name']} answered {exc.code}: {said.replace(key, '[key]') if key else said}") from None
    except (urllib.error.URLError, OSError) as exc:
        raise ProviderError(f"{p['name']} could not be reached at {base}: {getattr(exc, 'reason', None) or type(exc).__name__}") from None
    try:
        return json.loads(text)
    except ValueError:
        raise ProviderError(f"{p['name']} answered with something that is not JSON.") from None


def _opencode(p: dict, current: str, path: str) -> str:
    return current if p["id"] == "opencode-zen" and p.get("base_url") != OPENCODE_LEGACY else path


_models: dict[str, list[dict]] = {}


def _says_anthropic(entry: dict) -> bool:
    api = entry.get("api")
    if entry.get("recommended_api") == "messages" or (isinstance(api, dict) and "messages" in api):
        return True
    return any("anthropic" in str(entry.get(k) or "").lower() for k in ("owned_by", "provider", "type", "format"))


def models(p: dict) -> list[dict]:
    body = _request(p, "GET", _opencode(p, OPENCODE_MODELS, "/models"), timeout=20)
    rows = body.get("data") or body.get("models") or []
    out = {}
    for m in rows if isinstance(rows, list) else []:
        if not isinstance(m, dict):
            continue
        mid = str(m.get("id") or m.get("name") or "").removeprefix("models/")
        if mid:
            out[mid] = {"id": mid, "messages": p["id"] == "anthropic" or _says_anthropic(m)}
    listed = sorted(out.values(), key=lambda m: m["id"])
    _models[p["base_url"]] = listed
    return listed


def wire(p: dict, model: str) -> str:
    if p["id"] == "anthropic":
        return "messages"
    if p["id"] != "opencode-zen":
        return "chat-completions"
    if model.startswith("gpt-"):
        return "responses"
    listed = _models.get(p["base_url"])
    if listed is None:
        try:
            listed = models(p)
        except ProviderError:
            listed = []
    return "messages" if any(m["id"] == model and m["messages"] for m in listed) else "chat-completions"


def answers(p: dict) -> bool:
    try:
        _request(p, "GET", "/models", timeout=2)
        return True
    except ProviderError:
        return False


class Conversation:
    """One Chat turn: the earlier turns as plain words, the question, and the tools, in the provider's own format."""

    def __init__(self, p: dict, system: str, earlier: list[dict], question: str, tools: list[dict]) -> None:
        if not p.get("model"):
            raise ProviderError(f"Choose a model for {p['name']} in Preferences, Agents, Providers.")
        self.p = p
        self.system = system
        self.wire = wire(p, p["model"])
        if self.wire == "chat-completions":
            self.tools = [{"type": "function", "function": {"name": t["name"], "description": t["description"], "parameters": t["schema"]}} for t in tools]
            self.items: list[dict] = [{"role": "system", "content": system}]
        elif self.wire == "responses":
            self.tools = [{"type": "function", "name": t["name"], "description": t["description"], "parameters": t["schema"]} for t in tools]
            self.items = []
        else:
            self.tools = [{"name": t["name"], "description": t["description"], "input_schema": t["schema"]} for t in tools]
            self.items = []
        self.items.extend({"role": m["role"], "content": m["content"]} for m in earlier)
        self.items.append({"role": "user", "content": question})

    def step(self) -> tuple[str, list[dict], dict]:
        p = self.p
        if self.wire == "chat-completions":
            reply = _request(p, "POST", "/chat/completions", {"model": p["model"], "messages": self.items, "tools": self.tools, "tool_choice": "auto", "stream": False})
            message = ((reply.get("choices") or [{}])[0]).get("message")
            if not isinstance(message, dict):
                raise ProviderError(f"{p['name']} gave no answer.")
            self.items.append({k: v for k, v in message.items() if k in ("role", "content", "tool_calls")})
            calls = [{"id": c.get("id"), "name": (c.get("function") or {}).get("name"), "args": _args((c.get("function") or {}).get("arguments"))} for c in message.get("tool_calls") or []]
            used = reply.get("usage") or {}
            return str(message.get("content") or ""), [c for c in calls if c["id"] and c["name"]], {"input": used.get("prompt_tokens"), "output": used.get("completion_tokens")}
        if self.wire == "responses":
            reply = _request(p, "POST", "/responses", {"model": p["model"], "instructions": self.system, "input": self.items, "tools": self.tools})
            output = [o for o in reply.get("output") or [] if isinstance(o, dict)]
            self.items.extend(output)
            calls = [{"id": o.get("call_id"), "name": o.get("name"), "args": _args(o.get("arguments"))} for o in output if o.get("type") == "function_call"]
            text = "\n".join(c.get("text", "") for o in output if o.get("type") == "message" for c in o.get("content") or [] if isinstance(c, dict))
            used = reply.get("usage") or {}
            return text, [c for c in calls if c["id"] and c["name"]], {"input": used.get("input_tokens"), "output": used.get("output_tokens")}
        reply = _request(p, "POST", _opencode(p, OPENCODE_MESSAGES, "/messages"), {"model": p["model"], "max_tokens": MAX_TOKENS, "system": self.system, "messages": self.items, "tools": self.tools})
        content = [c for c in reply.get("content") or [] if isinstance(c, dict)]
        self.items.append({"role": "assistant", "content": content})
        calls = [{"id": c.get("id"), "name": c.get("name"), "args": c.get("input") or {}} for c in content if c.get("type") == "tool_use"]
        text = "\n".join(c.get("text", "") for c in content if c.get("type") == "text")
        used = reply.get("usage") or {}
        return text, [c for c in calls if c["id"] and c["name"]], {"input": used.get("input_tokens"), "output": used.get("output_tokens")}

    def answer(self, results: list[tuple[dict, str]]) -> None:
        if self.wire == "chat-completions":
            self.items.extend({"role": "tool", "tool_call_id": c["id"], "content": text} for c, text in results)
        elif self.wire == "responses":
            self.items.extend({"type": "function_call_output", "call_id": c["id"], "output": text} for c, text in results)
        else:
            self.items.append({"role": "user", "content": [{"type": "tool_result", "tool_use_id": c["id"], "content": text} for c, text in results]})


def _args(raw: object) -> dict:
    if isinstance(raw, dict):
        return raw
    try:
        value = json.loads(str(raw or "{}"))
    except ValueError:
        return {}
    return value if isinstance(value, dict) else {}
