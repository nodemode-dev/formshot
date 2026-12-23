import json
import os
import signal
import subprocess
import sys
import tempfile
import time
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
PROFILE = env("MCP_PROFILE")
PROFILE_HEADER = "x-formshot-mcp-profile"
NOT_YET = "This FormShot service has no MCP endpoint yet. ./formshot cli catalogue lists the engine's commands today."
NOT_RUNNING = "The FormShot service is not running: open FormShot, or run ./formshot serve --headless in the formshot folder, then retry."
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LAUNCHER = os.path.join(ROOT, "formshot.bat" if os.name == "nt" else "formshot")
START_WAIT = 90.0
STOP_WAIT = 10.0
_service: subprocess.Popen | None = None
_tried = False

if urllib.parse.urlsplit(SERVICE).hostname not in ("127.0.0.1", "localhost", "::1"):
    raise SystemExit("FormShot MCP only talks to the local FormShot service")


AGENT_KEY_FILE = "mcp-agent.key"


def data_dir() -> str:
    raw = env("DATA")
    if raw:
        return os.path.expanduser(raw)
    if getattr(sys, "frozen", False):
        return os.path.join(os.path.expanduser("~"), "FormShot")
    return os.path.join(ROOT, "workspace")


def agent_headers() -> dict:
    try:
        with open(os.path.join(data_dir(), AGENT_KEY_FILE), encoding="utf-8") as handle:
            token = handle.read().strip()
    except OSError:
        return {}
    return {"Authorization": f"Bearer {token}"} if token else {}


def log(text: str) -> None:
    print(f"[formshot mcp] {text}", file=sys.stderr, flush=True)


def reply_error(msg, code: int, text: str) -> str | None:
    if not isinstance(msg, dict) or msg.get("id") is None:
        return None
    return json.dumps({"jsonrpc": "2.0", "id": msg.get("id"), "error": {"code": code, "message": text}})


def caller_headers() -> dict:
    headers = agent_headers()
    if TAB:
        headers["x-formshot-tab"] = TAB
    if AGENT:
        headers["x-formshot-agent"] = AGENT
    if PROFILE:
        headers[PROFILE_HEADER] = PROFILE
    return headers


def post(line: str, msg) -> str:
    params = (msg.get("params") or {}) if isinstance(msg, dict) else {}
    version = (params.get("_meta") or {}).get("io.modelcontextprotocol/protocolVersion") or params.get("protocolVersion") or "2025-11-25"
    headers = {"Content-Type": "application/json", "Accept": "application/json", "MCP-Protocol-Version": version, **caller_headers()}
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


def healthy() -> bool:
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    try:
        with opener.open(SERVICE + "/api/health", timeout=2) as r:
            return r.status == 200
    except (urllib.error.URLError, OSError):
        return False


def start_service() -> bool:
    global _service, _tried
    if _tried or env("MCP_AUTOSTART", "1") == "0" or env("SERVICE") or not os.path.isfile(LAUNCHER):
        return False
    _tried = True
    port = str(urllib.parse.urlsplit(SERVICE).port or 8300)
    path = os.path.join(tempfile.gettempdir(), f"formshot-headless-{port}.log")
    child = {**os.environ, "FORMSHOT_PORT": port, "FSH_PORT": port, "FORMSHOT_HEADLESS": "1"}
    with open(path, "ab") as out:
        log(f"no FormShot service answered, so a headless one is starting (./formshot serve --headless on port {port}); its log: {path}")
        _service = subprocess.Popen([LAUNCHER, "serve", "--headless"], cwd=ROOT, env=child, stdin=subprocess.DEVNULL, stdout=out, stderr=out,
                                    start_new_session=(os.name != "nt"), creationflags=(0x208 if os.name == "nt" else 0))
    end = time.monotonic() + START_WAIT
    while time.monotonic() < end:
        if _service.poll() is not None:
            log(f"the headless service stopped at once (exit {_service.returncode}); see {path}")
            _service = None
            return False
        if healthy():
            return True
        time.sleep(0.5)
    log(f"the headless service did not answer within {START_WAIT:.0f} s; see {path}")
    return False


def stop_service() -> None:
    global _service
    started, _service = _service, None
    if started is None or started.poll() is not None:
        return
    log("stopping the headless service this bridge started")
    try:
        if os.name == "nt":
            started.terminate()
        else:
            os.killpg(started.pid, signal.SIGTERM)
        started.wait(STOP_WAIT)
    except (OSError, subprocess.TimeoutExpired):
        try:
            if os.name == "nt":
                started.kill()
            else:
                os.killpg(started.pid, signal.SIGKILL)
        except OSError:
            return


def serve(restart=None) -> None:
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    try:
        for line in sys.stdin:
            if not line.strip():
                continue
            out = forward(line, restart)
            if out:
                sys.stdout.write(out + "\n")
                sys.stdout.flush()
    finally:
        stop_service()


if __name__ == "__main__":
    serve(start_service)
