import asyncio
import base64
import hmac
import json
import logging
import os
import hashlib
import re
import secrets
import stat
import sys
import time
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request, WebSocket

from app.agent import config

HEADER = "x-formshot-window-key"
STDOUT_ENV = "FORMSHOT_WINDOW_KEY_STDOUT"
LINE = "formshot-window-key: "
CLAIM_ENV = "FORMSHOT_WINDOW_CLAIM_CODE"
CLAIM_PRINT_ENV = "FORMSHOT_WINDOW_CLAIM_PRINT"
CLAIM_LINE = "formshot window: open "
CLAIM_CLOSED = "This service hands its window key only to the window it opened. Open FormShot (the app, or the address ./formshot printed in its terminal)."
REFUSED = "Only the formshot window can do this"
AGENT_REFUSED = ("FormShot's MCP server needs its agent key. Connect through ./formshot mcp (the stdio bridge reads the key), "
                 "or run ./formshot agents install.")
READS = ("GET", "HEAD")
OPEN = ("/api/window/key", "/api/health")
AGENT_PATHS = ("/mcp", "/api/agent")
GUARDED = ("/api/",)
SIGNED_MAX = 1860
SIGNED_READS = (
    re.compile(r"/api/library/thumbnail/.+"),
    re.compile(r"/api/exchange/exports/[^/]+/download"),
    re.compile(r"/api/projects/[^/]+/thumb"),
    re.compile(r"/api/project-templates/demo/[^/]+/thumb"),
    re.compile(r"/api/packs/thumb/[^/]+"),
)
SOCKET_WAIT = 5.0
TICKET_LIFE = 30.0
SESSION_FILE = "window-session.json"
KEY = secrets.token_urlsafe(32)
_CLAIM_GIVEN = os.environ.pop(CLAIM_ENV, "").strip()
CLAIM_CODE = _CLAIM_GIVEN or secrets.token_urlsafe(18)
STATE = {"claimed": False, "secondClaim": False}
_DIGESTS: dict[str, bytes] = {"key": hashlib.sha256(KEY.encode("utf-8")).digest()}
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


SESSION_TAG = b"formshot-window-session\n"


def _seal(key_digest: bytes) -> str:
    return hmac.new(CLAIM_CODE.encode("utf-8"), SESSION_TAG + key_digest, hashlib.sha256).hexdigest()


def _save() -> None:
    target = _SESSION["path"]
    if target is None or not STATE["claimed"] or not _CLAIM_GIVEN:
        return
    temp = target.with_name(f".{SESSION_FILE}.{secrets.token_hex(6)}")
    fd = os.open(temp, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump({"key": _DIGESTS["key"].hex(), "mac": _seal(_DIGESTS["key"])}, handle)
        os.replace(temp, target)
    except OSError:
        temp.unlink(missing_ok=True)


def _private_record(target: Path) -> str | None:
    flags = os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0) | getattr(os, "O_CLOEXEC", 0)
    try:
        fd = os.open(target, flags)
    except OSError:
        return None
    try:
        st = os.fstat(fd)
        if not stat.S_ISREG(st.st_mode):
            return None
        if hasattr(os, "getuid") and (st.st_uid != os.getuid() or stat.S_IMODE(st.st_mode) & 0o077):
            return None
        with os.fdopen(os.dup(fd), "r", encoding="utf-8") as handle:
            return handle.read(4096)
    finally:
        os.close(fd)


def restore(data: Path) -> bool:
    if not _CLAIM_GIVEN or stdout_mode():
        return False
    target = Path(data) / SESSION_FILE
    _SESSION["path"] = target
    text = _private_record(target)
    try:
        record = json.loads(text) if text else None
        key = bytes.fromhex(record["key"]) if isinstance(record, dict) else None
        good = key is not None and len(key) == 32 and hmac.compare_digest(_seal(key), str(record.get("mac", "")))
    except (ValueError, KeyError, TypeError):
        good = False
    if not good:
        if os.path.lexists(target):
            target.unlink(missing_ok=True)
        return False
    _DIGESTS.update(key=key)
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


SIGNING_KEY = secrets.token_bytes(32)
SIGNATURE_PARAMS = ("fsx", "fss")


def canonical_query(query: str) -> str:
    from urllib.parse import parse_qsl

    pairs = sorted([k, v] for k, v in parse_qsl(query, keep_blank_values=True) if k not in SIGNATURE_PARAMS)
    return json.dumps(pairs, ensure_ascii=False, separators=(",", ":"))


def sign(path: str, exp: int, query: str = "") -> str:
    message = f"{int(exp)}\n{path}\n{canonical_query(query)}".encode("utf-8")
    digest = hmac.new(SIGNING_KEY, message, hashlib.sha256).digest()
    return base64.urlsafe_b64encode(digest).decode("ascii").rstrip("=")


def _signed_read(scope) -> bool:
    path = str(scope.get("path", ""))
    if not any(rule.fullmatch(path) for rule in SIGNED_READS):
        return False
    try:
        exp = int(_query(scope, "fsx") or "")
    except ValueError:
        return False
    given = _query(scope, "fss") or ""
    now = time.time()
    if not (now <= exp <= now + SIGNED_MAX) or not given or not given.isascii():
        return False
    raw = scope.get("query_string", b"").decode("latin-1")
    return hmac.compare_digest(sign(path, exp, raw).encode("ascii"), given.encode("ascii"))


class HideSignatures(logging.Filter):
    PATTERN = re.compile(r"([?&]fss=)[^&\s]*")

    def filter(self, record: logging.LogRecord) -> bool:
        if isinstance(record.args, tuple):
            record.args = tuple(self.PATTERN.sub(r"\1-", a) if isinstance(a, str) else a for a in record.args)
        return True


logging.getLogger("uvicorn.access").addFilter(HideSignatures())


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


@router.post("/signing-key")
def window_signing_key(request: Request) -> dict:
    require(request)
    return {"key": base64.urlsafe_b64encode(SIGNING_KEY).decode("ascii").rstrip("=")}


@router.post("/ticket")
def stream_ticket(request: Request) -> dict:
    require(request)
    return {"ticket": ticket()}


def _headers(scope) -> dict[str, str]:
    return {k.decode("latin-1").lower(): v.decode("latin-1") for k, v in scope.get("headers", [])}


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
    if method in READS and _signed_read(scope):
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
