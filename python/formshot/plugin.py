"""FormShot plugins in Python: decorators for commands, events and panels, run by FormShot's plugin host."""
import json
import os
import socket
import sys
import threading
import traceback
from pathlib import Path

__all__ = ["Plugin", "Message", "PluginError"]

LEVELS = ("debug", "info", "warning", "error")
MAX_LINE = 64 * 1024 * 1024
_START: dict | None = None
_IO = None
_INSTANCES: list = []


class PluginError(Exception):
    def __init__(self, message: str, code: str = "error"):
        super().__init__(message)
        self.code = code


class Message(dict):
    def __getattr__(self, name):
        try:
            return self[name]
        except KeyError:
            raise AttributeError(name) from None


class _Stdio:
    def __init__(self, reader, writer):
        self.reader = reader
        self.writer = writer
        self.lock = threading.Lock()

    def send(self, message: dict) -> None:
        data = (json.dumps(message, separators=(",", ":"), ensure_ascii=False, default=str) + "\n").encode("utf-8")
        with self.lock:
            self.writer.write(data)
            self.writer.flush()

    def read(self) -> dict | None:
        while True:
            line = self.reader.readline(MAX_LINE + 1)
            if not line:
                return None
            try:
                message = json.loads(line)
            except ValueError:
                continue
            if isinstance(message, dict):
                return message


class _Printed:
    encoding = "utf-8"

    def __init__(self, level: str):
        self.level = level
        self.buffer = ""

    def write(self, text) -> int:
        self.buffer += str(text)
        while "\n" in self.buffer:
            line, self.buffer = self.buffer.split("\n", 1)
            _send({"type": "log", "level": self.level, "text": line})
        return len(text)

    def flush(self) -> None:
        if self.buffer:
            _send({"type": "log", "level": self.level, "text": self.buffer})
            self.buffer = ""

    def isatty(self) -> bool:
        return False


def _take_stdio() -> _Stdio:
    global _IO
    reader = os.fdopen(os.dup(0), "rb")
    writer = os.fdopen(os.dup(1), "wb")
    os.dup2(2, 1)
    empty = os.open(os.devnull, os.O_RDONLY)
    os.dup2(empty, 0)
    os.close(empty)
    sys.stdin = open(os.devnull, "r", encoding="utf-8")
    _IO = _Stdio(reader, writer)
    sys.stdout = _Printed("info")
    return _IO


def _io() -> _Stdio:
    global _IO
    if _IO is None:
        _IO = _Stdio(sys.stdin.buffer, sys.stdout.buffer)
    return _IO


def _send(message: dict) -> None:
    try:
        _io().send(message)
    except (OSError, ValueError):
        pass


class _Channel:
    def __init__(self, port: int | None = None, token: str | None = None, name: str = "plugin", timeout: float | None = None):
        if not port or not token:
            raise PluginError("FormShot's scripting channel is not open (FORMSHOT_SCRIPTING_PORT and FORMSHOT_SCRIPTING_TOKEN are unset)", "not_running")
        self._token = token
        self._lock = threading.Lock()
        self._next = 0
        try:
            self._sock = socket.create_connection(("127.0.0.1", int(port)), timeout=10)
        except OSError as error:
            raise PluginError(f"FormShot's scripting channel at 127.0.0.1:{port} does not answer ({error})", "not_running") from None
        self._sock.settimeout(timeout)
        self._file = self._sock.makefile("rb")
        self.info = self.request("hello", client=name, capabilities=["command", "batch", "catalogue", "guide", "events", "link"])

    def request(self, op: str, **fields):
        with self._lock:
            self._next += 1
            ident = self._next
            message = {"id": ident, "token": self._token, "op": op, **fields}
            self._sock.sendall((json.dumps(message, separators=(",", ":")) + "\n").encode("utf-8"))
            while True:
                line = self._file.readline(MAX_LINE + 1)
                if not line:
                    raise PluginError("FormShot's scripting channel closed the connection", "closed")
                reply = json.loads(line)
                if isinstance(reply, dict) and reply.get("id") == ident:
                    break
        if "error" in reply:
            error = reply["error"] if isinstance(reply["error"], dict) else {"message": str(reply["error"])}
            raise PluginError(str(error.get("message") or "the command failed"), str(error.get("code") or "error"))
        return reply.get("result")

    def call(self, name: str, args: dict | None = None, **keywords):
        return self.request("command", name=name, args={**(args or {}), **keywords})

    def run_batch(self, label: str, commands: list):
        return self.request("batch", label=label, commands=commands)

    def catalogue(self):
        return self.request("catalogue")

    def guide(self, page: str | None = None):
        return self.request("guide", **({"page": page} if page else {}))

    def close(self) -> None:
        try:
            self._sock.close()
        except OSError:
            pass


class Plugin:
    def __init__(self):
        start = _START or {}
        self.manifest: dict = start.get("plugin") or {}
        self.id: str = self.manifest.get("id") or os.environ.get("FORMSHOT_PLUGIN_ID", "plugin")
        self.data = Path(start.get("data") or os.environ.get("FORMSHOT_PLUGIN_DATA") or os.getcwd())
        self._commands: dict = {}
        self._events: dict = {}
        self._panels: dict = {}
        self._client = None
        self._ran = False
        _INSTANCES.append(self)

    def command(self, command_id: str):
        def register(fn):
            self._commands[command_id] = fn
            return fn
        return register

    def on(self, event: str):
        def register(fn):
            self._events.setdefault(event, []).append(fn)
            return fn
        return register

    def panel(self, panel_id: str):
        def register(fn):
            self._panels[panel_id] = fn
            return fn
        return register

    @property
    def client(self):
        if self._client is None:
            port = os.environ.get("FORMSHOT_SCRIPTING_PORT")
            token = os.environ.get("FORMSHOT_SCRIPTING_TOKEN")
            try:
                from formshot.client import Client
            except ImportError:
                Client = _Channel
            self._client = Client(port=int(port) if port else None, token=token, name=f"plugin:{self.id}")
        return self._client

    def toast(self, text) -> None:
        _send({"type": "toast", "text": str(text)})

    def log(self, text, level: str = "info") -> None:
        _send({"type": "log", "level": level if level in LEVELS else "info", "text": str(text)})

    def set_panel(self, panel: str, values: dict) -> None:
        _send({"type": "panel_values", "panel": panel, "values": dict(values)})

    def _call(self, what: str, fn, value) -> None:
        try:
            fn(value)
        except Exception as error:
            self.log(f"{what} failed:\n{traceback.format_exc().rstrip()}", "error")
            if what.startswith("command"):
                self.toast(f"{self.manifest.get('name', self.id)}: {error}")

    def handle(self, message: dict) -> None:
        kind = message.get("type")
        if kind == "command":
            cid = message.get("id")
            fn = self._commands.get(cid)
            if fn is None:
                self.log(f"no handler for the command {cid!r}", "warning")
                return
            self._call(f"command {cid}", fn, Message(command=cid, plugin=self, client=_Lazy(self)))
        elif kind == "event":
            name = message.get("name")
            for fn in self._events.get(name, []):
                self._call(f"event {name}", fn, Message(name=name, data=message.get("data") or {}))
        elif kind == "panel":
            pid = message.get("panel")
            fn = self._panels.get(pid)
            if fn is None:
                self.log(f"no handler for the panel {pid!r}", "warning")
                return
            change = Message(panel=pid, field=message.get("field"), value=message.get("value"), values=message.get("values") or {})
            self._call(f"panel {pid}", fn, change)

    def run(self) -> None:
        if self._ran:
            return
        self._ran = True
        channel = _io()
        _send({"type": "ready"})
        while True:
            message = channel.read()
            if message is None:
                break
            self.handle(message)
        if self._client is not None:
            try:
                self._client.close()
            except Exception:
                pass


class _Lazy:
    def __init__(self, plugin: Plugin):
        self._plugin = plugin

    def __getattr__(self, name):
        return getattr(self._plugin.client, name)
