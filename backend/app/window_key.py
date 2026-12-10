import asyncio
import hmac
import json
import os
import hashlib
import re
import secrets
import sys
import time
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request, WebSocket
from fastapi.responses import JSONResponse

from app.agent import config

HEADER = "x-formshot-window-key"
STDOUT_ENV = "FORMSHOT_WINDOW_KEY_STDOUT"
LINE = "formshot-window-key: "
CLAIM_ENV = "FORMSHOT_WINDOW_CLAIM_CODE"
CLAIM_PRINT_ENV = "FORMSHOT_WINDOW_CLAIM_PRINT"
CLAIM_LINE = "formshot window: open "
CLAIM_CLOSED = "This service hands its window key only to the window it opened. Open FormShot (the app, or the address ./formshot printed in its terminal)."
REFUSED = "Only the formshot window can do this"
COOKIE = "formshot-window"
AGENT_REFUSED = ("FormShot's MCP server needs its agent key. Connect through ./formshot mcp (the stdio bridge reads the key), "
                 "or run ./formshot agents install.")
READS = ("GET", "HEAD")
OPEN = ("/api/window/key", "/api/health")
AGENT_PATHS = ("/mcp", "/api/agent")
GUARDED = ("/api/",)
COOKIE_PATH = "/api/"
COOKIE_SITES = ("same-origin", "none")
COOKIE_READS = (
    re.compile(r"/api/library/thumbnail/.+"),
    re.compile(r"/api/exchange/exports/[^/]+/download"),
    re.compile(r"/api/projects/[^/]+/thumb"),
    re.compile(r"/api/project-templates/demo/[^/]+/thumb"),
)
LOOPBACK = ("127.0.0.1", "localhost", "[::1]")
SOCKET_WAIT = 5.0
TICKET_LIFE = 30.0
SESSION_FILE = "window-session.json"
KEY = secrets.token_urlsafe(32)
_CLAIM_GIVEN = os.environ.pop(CLAIM_ENV, "").strip()
CLAIM_CODE = _CLAIM_GIVEN or secrets.token_urlsafe(18)
STATE = {"claimed": False, "secondClaim": False}
_DIGESTS: dict[str, bytes | None] = {"key": hashlib.sha256(KEY.encode("utf-8")).digest(), "cookie": None}
_SESSION: dict[str, Path | None] = {"path": None}
TICKETS: dict[str, float] = {}

router = APIRouter(prefix="/api/window", tags=["window"])


def stdout_mode() -> bool:
    return os.environ.get(STDOUT_ENV) == "1"


def valid(value) -> bool:
    return isinstance(value, str) and bool(value) and hmac.compare_digest(_digest(value), _DIGESTS["key"])


def held(request: Request) -> bool:
    return valid(request.headers.get(HEADER))


def require(request: Request) -> None:
    if not held(request):
        raise HTTPException(403, REFUSED)


def _digest(value: str) -> bytes:
    return hashlib.sha256(value.encode("utf-8")).digest()


def _same(given, expected: str) -> bool:
    return isinstance(given, str) and bool(given) and hmac.compare_digest(_digest(given), _digest(expected))


def _save() -> None:
    target = _SESSION["path"]
    if target is None or not STATE["claimed"]:
        return
    temp = target.with_name(f".{SESSION_FILE}.{secrets.token_hex(6)}")
    fd = os.open(temp, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump({"code": _digest(CLAIM_CODE).hex(), **{k: v.hex() for k, v in _DIGESTS.items() if v is not None}}, handle)
        os.replace(temp, target)
    except OSError:
        temp.unlink(missing_ok=True)


def restore(data: Path) -> bool:
    if not _CLAIM_GIVEN or stdout_mode():
        return False
    target = Path(data) / SESSION_FILE
    _SESSION["path"] = target
    try:
        record = json.loads(target.read_text(encoding="utf-8"))
        if not hmac.compare_digest(bytes.fromhex(record["code"]), _digest(CLAIM_CODE)):
            return False
        _DIGESTS.update(key=bytes.fromhex(record["key"]), cookie=bytes.fromhex(record["cookie"]) if record.get("cookie") else None)
    except (OSError, ValueError, KeyError, TypeError):
        return False
    STATE["claimed"] = True
    return True


def claim_printable() -> bool:
    if stdout_mode() or config.env("HEADLESS") == "1":
        return False
    if os.environ.get(CLAIM_PRINT_ENV) == "1":
        return True
    try:
        return sys.stderr.isatty()
    except (AttributeError, ValueError):
        return False


def announce(base: str) -> bool:
    if not claim_printable():
        return False
    print(f"{CLAIM_LINE}{base}/#claim={CLAIM_CODE}", file=sys.stderr, flush=True)
    return True


def claim(code=None) -> str | None:
    if not _same(code, CLAIM_CODE):
        return None
    if STATE["claimed"]:
        STATE["secondClaim"] = True
        return None
    STATE["claimed"] = True
    _save()
    return KEY


def ticket() -> str:
    now = time.monotonic()
    for old in [t for t, made in TICKETS.items() if now - made > TICKET_LIFE]:
        TICKETS.pop(old, None)
    value = secrets.token_urlsafe(24)
    TICKETS[value] = now
    return value


def ticket_live(value) -> bool:
    made = TICKETS.get(value) if isinstance(value, str) and value else None
    return made is not None and time.monotonic() - made <= TICKET_LIFE


def cookie_valid(value) -> bool:
    digest = _DIGESTS.get("cookie")
    return digest is not None and isinstance(value, str) and bool(value) and hmac.compare_digest(_digest(value), digest)


def new_cookie() -> str:
    value = secrets.token_urlsafe(32)
    _DIGESTS["cookie"] = _digest(value)
    _save()
    return value


def redeem(value) -> bool:
    if not isinstance(value, str) or not value:
        return False
    made = TICKETS.pop(value, None)
    return made is not None and time.monotonic() - made <= TICKET_LIFE


def held_or_ticket(request: Request) -> None:
    if not held(request) and not redeem(request.query_params.get("ticket")):
        raise HTTPException(403, REFUSED)


async def socket_admitted(ws: WebSocket) -> bool:
    try:
        first = json.loads(await asyncio.wait_for(ws.receive_text(), timeout=SOCKET_WAIT))
    except Exception:
        return False
    return isinstance(first, dict) and first.get("type") == "key" and valid(first.get("key"))


@router.post("/key")
async def claim_key(request: Request) -> dict:
    if stdout_mode() or config.env("HEADLESS") == "1":
        raise HTTPException(404, "Not Found")
    try:
        body = await request.json()
    except ValueError:
        body = {}
    code = body.get("code") if isinstance(body, dict) else None
    if not STATE["claimed"] and not claim_printable():
        raise HTTPException(404, CLAIM_CLOSED)
    key = claim(code)
    if key is None:
        if STATE["claimed"] and _same(code, CLAIM_CODE):
            raise HTTPException(409, "The window key was already given to a window of this engine.")
        raise HTTPException(403, CLAIM_CLOSED)
    return {"key": key}


@router.get("/key")
def key_state() -> dict:
    return {"claimed": STATE["claimed"], "secondClaim": STATE["secondClaim"], "packaged": stdout_mode()}


@router.post("/ticket")
def stream_ticket(request: Request) -> dict:
    require(request)
    return {"ticket": ticket()}


@router.post("/cookie")
def window_cookie(request: Request) -> JSONResponse:
    require(request)
    out = JSONResponse({"ok": True})
    out.set_cookie(cookie_name(_port(request.scope)), new_cookie(), httponly=True, samesite="strict", path=COOKIE_PATH)
    return out


def _headers(scope) -> dict[str, str]:
    return {k.decode("latin-1").lower(): v.decode("latin-1") for k, v in scope.get("headers", [])}


def cookie_name(port: int) -> str:
    return f"{COOKIE}-{int(port)}"


def _port(scope) -> int:
    server = scope.get("server") or ("", 0)
    return int(server[1] or 0)


def _host_name(value: str) -> str:
    value = value.strip().lower()
    if value.startswith("["):
        return value[: value.find("]") + 1]
    return value.rsplit(":", 1)[0] if value.count(":") == 1 else value


def _cookie(headers: dict[str, str], name: str) -> str | None:
    for part in headers.get("cookie", "").split(";"):
        key, _, value = part.strip().partition("=")
        if key == name:
            return value
    return None


def _cookie_read(scope, headers: dict[str, str]) -> bool:
    if headers.get("sec-fetch-site") not in COOKIE_SITES or _host_name(headers.get("host", "")) not in LOOPBACK:
        return False
    origin = headers.get("origin")
    if origin and _host_name(origin.split("://", 1)[-1]) not in LOOPBACK:
        return False
    path = str(scope.get("path", ""))
    return any(rule.fullmatch(path) for rule in COOKIE_READS) and cookie_valid(_cookie(headers, cookie_name(_port(scope))))


def _bearer(headers: dict[str, str]) -> str | None:
    scheme, _, value = headers.get("authorization", "").partition(" ")
    return value.strip() if scheme.lower() == "bearer" and value.strip() else None


def _query(scope, name: str) -> str | None:
    from urllib.parse import parse_qs

    found = parse_qs(scope.get("query_string", b"").decode("latin-1")).get(name)
    return found[0] if found else None


def is_agent_path(path: str) -> bool:
    return any(path == p or path.startswith(p + "/") for p in AGENT_PATHS) and not path.startswith("/api/agent/")


def caller(scope) -> str | None:
    headers = _headers(scope)
    path, method = str(scope.get("path", "")), scope.get("method")
    if valid(headers.get(HEADER)):
        return "window"
    if is_agent_path(path):
        from app import agent_key
        from app.agent import agent_programs

        if agent_key.valid(_bearer(headers)):
            return "agent"
        if agent_programs.valid(headers.get(agent_programs.TOKEN_HEADER)):
            return "tab"
        return None
    if method in READS and _cookie_read(scope, headers):
        return "window"
    if method in READS and ticket_live(_query(scope, "ticket")):
        return "ticket"
    return None


class WindowKeyGuard:
    def __init__(self, app) -> None:
        self.app = app

    async def __call__(self, scope, receive, send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        path, method = str(scope.get("path", "")), scope.get("method")
        if method == "OPTIONS" or path in OPEN or (not is_agent_path(path) and not path.startswith(GUARDED)):
            await self.app(scope, receive, send)
            return
        who = caller(scope)
        if who is not None:
            await self.app({**scope, "formshot_caller": who}, receive, send)
            return
        body = json.dumps({"detail": AGENT_REFUSED if is_agent_path(path) else REFUSED}).encode("utf-8")
        await send({"type": "http.response.start", "status": 403, "headers": [(b"content-type", b"application/json"), (b"content-length", str(len(body)).encode())]})
        await send({"type": "http.response.body", "body": body})
