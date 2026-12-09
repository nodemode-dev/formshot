import hashlib
import hmac
import os
import secrets
from pathlib import Path

FILE_NAME = "mcp-agent.key"
_STATE: dict = {"digest": None, "path": None}


def _digest(value: str) -> bytes:
    return hashlib.sha256(value.encode("utf-8")).digest()


def path_in(data: Path) -> Path:
    return Path(data) / FILE_NAME


def issue(data: Path) -> Path:
    data = Path(data)
    data.mkdir(parents=True, exist_ok=True)
    token = secrets.token_urlsafe(32)
    target = path_in(data)
    temp = target.with_name(f".{FILE_NAME}.{secrets.token_hex(6)}")
    fd = os.open(temp, os.O_WRONLY | os.O_CREAT | os.O_EXCL, 0o600)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            handle.write(token + "\n")
        os.replace(temp, target)
    except OSError:
        temp.unlink(missing_ok=True)
        raise
    _STATE.update(digest=_digest(token), path=target)
    return target


def ensure(data: Path) -> Path:
    if _STATE["digest"] is None:
        return issue(data)
    return _STATE["path"]


def valid(value) -> bool:
    digest = _STATE["digest"]
    return digest is not None and isinstance(value, str) and bool(value) and hmac.compare_digest(_digest(value), digest)


def read(data: Path) -> str | None:
    try:
        token = path_in(data).read_text(encoding="utf-8").strip()
    except OSError:
        return None
    return token or None


def withdraw() -> None:
    target, digest = _STATE["path"], _STATE["digest"]
    _STATE.update(digest=None, path=None)
    if target is None or digest is None:
        return
    try:
        held = Path(target).read_text(encoding="utf-8").strip()
        if hmac.compare_digest(_digest(held), digest):
            Path(target).unlink()
    except OSError:
        pass
