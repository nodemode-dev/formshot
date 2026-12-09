import asyncio
import hmac
import json
import os
import hashlib
import secrets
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
READS = ("GET", "HEAD", "OPTIONS")
OPEN = ("/api/agent", "/mcp", "/api/window/key")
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


def _save() -> None:
    target = _SESSION["path"]
    if target is None or not STATE["claimed"]:
        return
    temp = target.with_name(f".{SESSION_FILE}.{secrets.token_hex(6)}")
    fd = os.open(temp, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump({"code": _digest(CLAIM_CODE).hex(), "key": _DIGESTS["key"].hex()}, handle)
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
        _DIGESTS["key"] = bytes.fromhex(record["key"])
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
def stream_ticket() -> dict:
    return {"ticket": ticket()}


class WindowKeyGuard:
    def __init__(self, app) -> None:
        self.app = app

    async def __call__(self, scope, receive, send) -> None:
        if scope["type"] != "http" or scope.get("method") in READS or str(scope.get("path", "")) in OPEN:
            await self.app(scope, receive, send)
            return
        given = next((v.decode("latin-1") for k, v in scope.get("headers", []) if k.decode("latin-1").lower() == HEADER), None)
        if valid(given):
            await self.app(scope, receive, send)
            return
        body = json.dumps({"detail": REFUSED}).encode("utf-8")
        await send({"type": "http.response.start", "status": 403, "headers": [(b"content-type", b"application/json"), (b"content-length", str(len(body)).encode())]})
        await send({"type": "http.response.body", "body": body})
