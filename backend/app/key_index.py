"""Which keys are saved, with their last four characters, read without opening the keychain. Never holds a key on disk."""
import json
import os
import tempfile
import threading

from app import form_secrets
from app.agent import config

ADOPTED = ".adopted"

_asked = {"once": False}
_held: dict[str, str] = {}
_lock = threading.RLock()


def _path():
    return config.data_dir() / "keys.json"


def _read() -> dict:
    try:
        d = json.loads(_path().read_text(encoding="utf-8"))
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}


def _write(d: dict) -> None:
    fd, temp = tempfile.mkstemp(dir=_path().parent, prefix=".keys-", suffix=".tmp")
    try:
        os.chmod(temp, 0o600)
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            json.dump(d, f)
        os.replace(temp, _path())
    except BaseException:
        os.unlink(temp)
        raise


def _note(name: str, value: str) -> None:
    _held[name] = value
    _write({**_read(), name: {"last4": value[-4:] if len(value) >= 8 else ""}})


def _drop(name: str) -> None:
    _held.pop(name, None)
    d = _read()
    if d.pop(name, None) is not None:
        _write(d)


def put(name: str, value: str) -> None:
    with _lock:
        form_secrets.set(name, value)
        _note(name, value)


def get(name: str) -> str | None:
    """For a feature about to use the key. A refusal raises SecretsError and changes nothing, so the next use asks again."""
    with _lock:
        if name in _held:
            return _held[name]
        value = form_secrets.get(name)
        if value:
            _note(name, value)
        else:
            _drop(name)
        return value


def delete(name: str) -> None:
    with _lock:
        form_secrets.delete(name)
        _drop(name)


def summary(name: str) -> tuple[bool, str]:
    if not _asked["once"]:
        _asked["once"] = True
        try:
            adopt()
        except (form_secrets.SecretsError, OSError):
            pass
    e = _read().get(name)
    return isinstance(e, dict), str(e.get("last4", "")) if isinstance(e, dict) else ""


def adopt() -> None:
    """Keys saved before keys.json existed get an entry, once per install. Reads names only."""
    with _lock:
        d = _read()
        if d.get(ADOPTED) is not True:
            _write({**{name: {"last4": ""} for name in form_secrets.names()}, **d, ADOPTED: True})


def store() -> str:
    return "system" if form_secrets._keychain() is not None else "file"
