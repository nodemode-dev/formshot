import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request


def env(key: str, default: str = "") -> str:
    for name in (f"FORMSHOT_{key}", f"FSH_{key}"):
        value = os.environ.get(name, "").strip()
        if value:
            return value
    return default


SERVICE = env("SERVICE", "http://127.0.0.1:" + env("PORT", "8300")).rstrip("/")
URL = SERVICE + "/mcp"
TAB = env("TAB_TOKEN")
AGENT = env("AGENT")
NOT_YET = "This FormShot service has no MCP endpoint yet. ./formshot cli catalogue lists the engine's commands today."
NOT_RUNNING = "The FormShot service is not running: open FormShot, or run ./formshot backend in the formshot folder, then retry."

if urllib.parse.urlsplit(SERVICE).hostname not in ("127.0.0.1", "localhost", "::1"):
    raise SystemExit("FormShot MCP only talks to the local FormShot service")


def log(text: str) -> None:
    print(f"[formshot mcp] {text}", file=sys.stderr, flush=True)


def reply_error(msg, code: int, text: str) -> str | None:
    if not isinstance(msg, dict) or msg.get("id") is None:
        return None
    return json.dumps({"jsonrpc": "2.0", "id": msg.get("id"), "error": {"code": code, "message": text}})


def post(line: str, msg) -> str:
    params = (msg.get("params") or {}) if isinstance(msg, dict) else {}
    version = (params.get("_meta") or {}).get("io.modelcontextprotocol/protocolVersion") or params.get("protocolVersion") or "2025-11-25"
    headers = {"Content-Type": "application/json", "Accept": "application/json", "MCP-Protocol-Version": version}
    if TAB:
        headers["x-formshot-tab"] = TAB
    if AGENT:
        headers["x-formshot-agent"] = AGENT
    req = urllib.request.Request(URL, data=line.encode(), method="POST", headers=headers)
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    with opener.open(req, timeout=660) as r:
        return r.read().decode()


def forward(line: str, restart=None) -> str | None:
    try:
        msg = json.loads(line)
    except ValueError:
        return json.dumps({"jsonrpc": "2.0", "id": None, "error": {"code": -32700, "message": "Parse error"}})
    try:
        body = post(line, msg)
    except urllib.error.HTTPError as exc:
        if exc.code in (404, 405):
            log(NOT_YET)
            return reply_error(msg, -32601, NOT_YET)
        body = exc.read().decode() or ""
    except (urllib.error.URLError, OSError) as exc:
        log(f"the service is not answering at {URL}: {exc}")
        if restart is not None and restart():
            return forward(line)
        return reply_error(msg, -32000, NOT_RUNNING)
    if not isinstance(msg, dict) or msg.get("id") is None:
        return None
    return body.strip() or None


def serve(restart=None) -> None:
    for line in sys.stdin:
        if not line.strip():
            continue
        out = forward(line, restart)
        if out:
            sys.stdout.write(out + "\n")
            sys.stdout.flush()


if __name__ == "__main__":
    serve()
