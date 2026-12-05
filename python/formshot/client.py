"""A standard-library client for FormShot's local scripting channel (protocol 1)."""

import base64
import itertools
import json
import keyword
import os
import queue
import socket
import struct
import sys
import threading
import time
from pathlib import Path

PROTOCOL = 1
MAX_LINE = 64 * 1024 * 1024
EVENTS = ("selection", "saved", "opened", "imported", "render_finished", "document_changed")
_SKIP = object()


class FormShotError(Exception):
    def __init__(self, message: str, code: str = "error"):
        super().__init__(message)
        self.code = code
        self.message = message


class NotRunning(FormShotError):
    def __init__(self, message: str):
        super().__init__(message, "not_running")


class ConnectionLost(FormShotError):
    def __init__(self, message: str):
        super().__init__(message, "connection_lost")


class CommandError(FormShotError):
    def __init__(self, message: str, code: str, name: str | None = None, index: int | None = None, error: dict | None = None):
        super().__init__(message, code)
        self.name = name
        self.index = index
        self.error = error or {}

    def __str__(self) -> str:
        where = f"{self.name}: " if self.name else ""
        at = f" (batch command {self.index})" if self.index is not None else ""
        return f"{where}{self.message} [{self.code}]{at}"


def home() -> Path:
    given = os.environ.get("FORMSHOT_HOME")
    return Path(given).expanduser() if given else Path.home()


def discovery_path() -> Path:
    return home() / ".formshot" / "scripting.json"


def agent_output(make: bool = False) -> Path:
    path = home() / ".formshot" / "agent-output"
    if make and not path.is_dir():
        for folder in (path.parent, path):
            folder.mkdir(mode=0o700, exist_ok=True)
    return path


def _alive(pid) -> bool:
    if not isinstance(pid, int) or pid <= 0 or os.name == "nt":
        return True
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except OSError:
        return True
    return True


def discover() -> dict:
    path = discovery_path()
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except FileNotFoundError:
        raise NotRunning(f"No FormShot service is running: {path} does not exist.") from None
    except (OSError, ValueError) as error:
        raise NotRunning(f"The discovery file {path} cannot be read: {error}") from None
    if not isinstance(data, dict) or not isinstance(data.get("port"), int) or not isinstance(data.get("token"), str):
        raise NotRunning(f"The discovery file {path} has no port and token.")
    if data.get("protocol") != PROTOCOL:
        raise NotRunning(f"The running FormShot speaks scripting protocol {data.get('protocol')}; this client speaks {PROTOCOL}.")
    if not _alive(data.get("pid")):
        raise NotRunning(f"The FormShot service that wrote {path} (process {data.get('pid')}) is no longer running.")
    return data


def _endpoint(port, token) -> tuple[int, str]:
    if port is None and token is None:
        env_port, env_token = os.environ.get("FORMSHOT_SCRIPTING_PORT"), os.environ.get("FORMSHOT_SCRIPTING_TOKEN")
        if env_port and env_token:
            try:
                return int(env_port), env_token
            except ValueError:
                raise NotRunning(f"FORMSHOT_SCRIPTING_PORT is not a port number: {env_port!r}") from None
        found = discover()
        return found["port"], found["token"]
    if port is None or token is None:
        raise ValueError("give both port and token, or neither")
    return int(port), str(token)


def _ident(part: str) -> str:
    return part + "_" if keyword.iskeyword(part) else part


def _arg_name(name: str) -> str:
    return name[:-1] if name.endswith("_") and keyword.iskeyword(name[:-1]) else name


def kind(prop: dict) -> str:
    if "enum" in prop:
        return " | ".join(json.dumps(v) for v in prop["enum"])
    for many in ("anyOf", "oneOf"):
        if isinstance(prop.get(many), list):
            return " or ".join(dict.fromkeys(kind(p) for p in prop[many] if isinstance(p, dict)))
    value = prop.get("type", "value")
    if isinstance(value, list):
        return " or ".join(str(v) for v in value)
    if value == "array" and isinstance(prop.get("items"), dict):
        return f"array of {kind(prop['items'])}"
    return str(value)


def _signature(schema: dict) -> str:
    props = schema.get("properties") or {}
    required = set(schema.get("required") or [])
    names = [_ident(k) for k in props if k in required] + [_ident(k) + "=..." for k in props if k not in required]
    return ", ".join(names)


class Command:
    def __init__(self, runner, spec: dict, children: dict | None = None):
        self._runner = runner
        self._children = children or {}
        self.name = spec["name"]
        self.spec = spec
        self.schema = spec.get("inputSchema") or spec.get("args") or {}
        self.__name__ = self.name.rsplit(".", 1)[-1]
        self.__qualname__ = self.name
        lines = [f"{self.name}({_signature(self.schema)})", "", spec.get("description", "")]
        required = set(self.schema.get("required") or [])
        for key, prop in (self.schema.get("properties") or {}).items():
            prop = prop if isinstance(prop, dict) else {}
            text = prop.get("description", "")
            need = ", required" if key in required else ""
            lines.append(f"  {_ident(key)} ({kind(prop)}{need}){': ' + text if text else ''}")
        self.__doc__ = "\n".join(lines).rstrip()

    def args(self, positional: tuple, keywords: dict) -> dict:
        if len(positional) > 1 or (positional and not isinstance(positional[0], dict)):
            raise TypeError(f"{self.name} takes its arguments as keywords, or one dict")
        args = dict(positional[0]) if positional else {}
        for key, value in keywords.items():
            args[_arg_name(key)] = value
        return args

    def __call__(self, *positional, **keywords):
        return self._runner(self.name, self.args(positional, keywords))

    def __getattr__(self, attr: str):
        if attr.startswith("_") or attr not in self._children:
            raise AttributeError(f"{self.name} has no attribute {attr}")
        return Namespace(self._runner, self.name, self._children).__getattr__(attr)

    def __repr__(self) -> str:
        return f"<formshot command {self.name}>"


class Namespace:
    def __init__(self, runner, path: str, tree: dict):
        self._runner = runner
        self._path = path
        self._tree = tree

    def __getattr__(self, attr: str):
        if attr.startswith("__"):
            raise AttributeError(attr)
        node = self._tree.get(attr)
        if node is None:
            where = f"{self._path}." if self._path else ""
            raise AttributeError(f"FormShot has no command or group {where}{_arg_name(attr)}")
        path = f"{self._path}.{_arg_name(attr)}" if self._path else _arg_name(attr)
        if "\0" not in node:
            return Namespace(self._runner, path, node)
        return Command(self._runner, node["\0"], {k: v for k, v in node.items() if k != "\0"})

    def __dir__(self):
        return sorted(k for k in self._tree if k != "\0")

    def __repr__(self) -> str:
        return f"<formshot commands {self._path or '(all)'}: {', '.join(sorted(self._tree))}>"


def _tree(commands: list) -> dict:
    root: dict = {}
    for spec in commands:
        node = root
        for part in (_ident(p) for p in spec["name"].split(".")):
            node = node.setdefault(part, {})
        node["\0"] = spec
    return root


class Batch:
    def __init__(self, client, label: str):
        self._client = client
        self.label = label
        self.commands: list[dict] = []
        self.results: list | None = None

    def add(self, command: str, args: dict | None = None, /, **keywords) -> int:
        merged = dict(args or {})
        merged.update({_arg_name(k): v for k, v in keywords.items()})
        self.commands.append({"name": command, "args": merged})
        return len(self.commands) - 1

    def _queue(self, name: str, args: dict) -> int:
        self.commands.append({"name": name, "args": args})
        return len(self.commands) - 1

    def __getattr__(self, attr: str):
        if attr.startswith("_"):
            raise AttributeError(attr)
        return Namespace(self._queue, "", self._client._commands()).__getattr__(attr)

    def __enter__(self):
        return self

    def __exit__(self, kind, value, tb):
        if kind is None and self.commands:
            self.results = self._client.run_batch(self.label, self.commands)
        return False


class Link:
    def __init__(self, client, source: str):
        self._client = client
        self.source = source

    def hello(self, client: str | None = None, protocol: int = PROTOCOL) -> dict:
        return self._client.request("link.hello", source=self.source, client=client or self._client.name, protocol=protocol)

    def sync(self, upserts: list | None = None, deletes: list | None = None, txn: int | None = None, complete: bool = False, label: str = "") -> dict:
        if txn is None:
            txn = time.time_ns() // 1000
        return self._client.request("link.sync", source=self.source, label=label or f"Sync from {self.source}", txn=txn,
                                    complete=complete, upserts=list(upserts or []), deletes=list(deletes or []))

    def camera(self, position, target, focal_length_mm: float, sensor_width_mm: float | None = None) -> dict:
        fields = {"source": self.source, "position": list(position), "target": list(target), "focal_length_mm": focal_length_mm}
        if sensor_width_mm is not None:
            fields["sensor_width_mm"] = sensor_width_mm
        return self._client.request("link.camera", **fields)

    def status(self) -> dict:
        return self._client.request("link.status", source=self.source)

    def forget(self) -> dict:
        return self._client.call("link.forget", {"source": self.source})


def pack_f32(values) -> str:
    flat = [float(v) for v in _flatten(values)]
    return base64.b64encode(struct.pack(f"<{len(flat)}f", *flat)).decode("ascii")


def pack_u32(values) -> str:
    flat = [int(v) for v in _flatten(values)]
    return base64.b64encode(struct.pack(f"<{len(flat)}I", *flat)).decode("ascii")


def _flatten(values):
    for v in values:
        if isinstance(v, (list, tuple)):
            yield from _flatten(v)
        else:
            yield v


def upsert(key: str, name: str, matrix=None, parent: str | None = None, positions=None, normals=None, uvs=None, indices=None,
           material: dict | None = None, metadata: dict | None = None) -> dict:
    item = {"key": key, "name": name, "parent": parent,
            "matrix": list(matrix) if matrix is not None else [1.0, 0, 0, 0, 0, 1.0, 0, 0, 0, 0, 1.0, 0, 0, 0, 0, 1.0]}
    if positions is not None:
        mesh = {"positions": pack_f32(positions)}
        if normals is not None:
            mesh["normals"] = pack_f32(normals)
        if uvs is not None:
            mesh["uvs"] = pack_f32(uvs)
        if indices is not None:
            mesh["indices"] = pack_u32(indices)
        item["mesh"] = mesh
    if material is not None:
        item["material"] = material
    if metadata is not None:
        item["metadata"] = {str(k): str(v) for k, v in metadata.items()}
    return item


class Client:
    def __init__(self, port: int | None = None, token: str | None = None, host: str = "127.0.0.1", name: str = "python",
                 timeout: float | None = None, connect_timeout: float = 10.0):
        self.info: dict = {}
        self._closed = True
        port, token = _endpoint(port, token)
        self.name = name
        self.timeout = timeout
        self._token = token
        self._ids = itertools.count(1)
        self._lock = threading.Lock()
        self._pending: dict = {}
        self._handlers: dict[str, list] = {}
        self._subscribed: set[str] = set()
        self._events: queue.Queue = queue.Queue()
        self._events_thread: threading.Thread | None = None
        self._catalogue: dict | None = None
        self._tree: dict | None = None
        self._closed = False
        self._lost: str | None = None
        try:
            self._sock = socket.create_connection((host, port), timeout=connect_timeout)
        except OSError as error:
            raise NotRunning(f"FormShot's scripting channel at {host}:{port} does not answer ({error}).") from None
        self._sock.settimeout(None)
        self._rfile = self._sock.makefile("rb")
        self._reader = threading.Thread(target=self._read, name="formshot-reader", daemon=True)
        self._reader.start()
        try:
            self.info = self.request("hello", client=name, capabilities=["command", "batch", "catalogue", "guide", "events", "link"])
        except BaseException:
            self.close()
            raise

    def __enter__(self):
        return self

    def __exit__(self, *exc):
        self.close()
        return False

    def __repr__(self) -> str:
        info = getattr(self, "info", {}) or {}
        return f"<formshot.Client version={info.get('version')} headless={info.get('headless')}>"

    @property
    def version(self) -> str | None:
        return (self.info or {}).get("version")

    @property
    def headless(self) -> bool:
        return bool((self.info or {}).get("headless"))

    @property
    def capabilities(self) -> list:
        return list((self.info or {}).get("capabilities") or [])

    def close(self) -> None:
        if self._closed:
            return
        self._closed = True
        with self._lock:
            self._lost = self._lost or "closed by this client"
        try:
            self._sock.shutdown(socket.SHUT_RDWR)
        except OSError:
            pass
        self._sock.close()
        self._events.put(_SKIP)

    def _read(self) -> None:
        reason = "the service closed the connection"
        try:
            while True:
                line = self._rfile.readline(MAX_LINE + 1)
                if not line:
                    break
                if len(line) > MAX_LINE:
                    reason = "the service sent a line over 64 MiB"
                    break
                try:
                    message = json.loads(line)
                except ValueError:
                    continue
                if not isinstance(message, dict):
                    continue
                if "event" in message and "id" not in message:
                    self._events.put((message.get("event"), message.get("data") or {}))
                    continue
                with self._lock:
                    slot = self._pending.pop(_key(message.get("id")), None)
                if slot is not None:
                    slot[1] = message
                    slot[0].set()
        except OSError as error:
            reason = f"the connection failed ({error})"
        finally:
            with self._lock:
                self._lost = "closed by this client" if self._closed else reason
                waiting = list(self._pending.values())
                self._pending.clear()
            for slot in waiting:
                slot[0].set()

    def _send(self, message: dict) -> None:
        data = (json.dumps(message, separators=(",", ":"), ensure_ascii=False) + "\n").encode("utf-8")
        if len(data) > MAX_LINE:
            raise FormShotError("the request is over the channel's 64 MiB line limit", "too_large")
        with self._lock:
            if self._lost:
                raise ConnectionLost(f"FormShot's scripting channel is closed: {self._lost}.")
            self._sock.sendall(data)

    def request(self, op: str, timeout: float | None = None, /, **fields):
        return self._request(op, fields, timeout, None)

    def _request(self, op: str, fields: dict, timeout: float | None, name: str | None):
        ident = next(self._ids)
        slot = [threading.Event(), None]
        message = {"id": ident, "token": self._token, "op": op}
        message.update(fields)
        with self._lock:
            if self._lost:
                raise ConnectionLost(f"FormShot's scripting channel is closed: {self._lost}.")
            self._pending[_key(ident)] = slot
        try:
            self._send(message)
        except OSError as error:
            with self._lock:
                self._pending.pop(_key(ident), None)
            raise ConnectionLost(f"FormShot's scripting channel failed: {error}") from None
        wait = self.timeout if timeout is None else timeout
        if not slot[0].wait(wait):
            with self._lock:
                self._pending.pop(_key(ident), None)
            raise FormShotError(f"{name or op} got no answer within {wait} s", "timeout")
        reply = slot[1]
        if reply is None:
            raise ConnectionLost(f"FormShot's scripting channel closed before {name or op} was answered: {self._lost}.")
        error = reply.get("error")
        if error is not None:
            if not isinstance(error, dict):
                error = {"message": str(error)}
            index = error.get("index", reply.get("index"))
            raise CommandError(str(error.get("message") or "the request failed"), str(error.get("code") or "error"),
                               name or error.get("name"), index if isinstance(index, int) else None, error)
        return reply.get("result")

    def call(self, command: str, args: dict | None = None, timeout: float | None = None, /, **keywords):
        merged = dict(args or {})
        merged.update({_arg_name(k): v for k, v in keywords.items()})
        return self._request("command", {"name": command, "args": merged}, timeout, command)

    def _run(self, name: str, args: dict):
        return self._request("command", {"name": name, "args": args}, None, name)

    def run_batch(self, label: str, commands: list, timeout: float | None = None) -> list:
        items = []
        for entry in commands:
            if isinstance(entry, dict):
                items.append({"name": entry["name"], "args": dict(entry.get("args") or {})})
            else:
                name, args = entry
                items.append({"name": name, "args": dict(args or {})})
        try:
            result = self._request("batch", {"label": label, "commands": items}, timeout, None)
        except CommandError as error:
            if error.index is not None and 0 <= error.index < len(items) and error.name is None:
                error.name = items[error.index]["name"]
            raise
        return list((result or {}).get("results") or [])

    def batch(self, label: str, commands: list | None = None):
        if commands is not None:
            return self.run_batch(label, commands)
        return Batch(self, label)

    def catalogue(self, refresh: bool = False) -> dict:
        if self._catalogue is None or refresh:
            self._catalogue = self.request("catalogue")
            self._tree = None
        return self._catalogue

    def _commands(self) -> dict:
        if self._tree is None:
            self._tree = _tree(self.catalogue().get("commands") or [])
        return self._tree

    def command_names(self) -> list[str]:
        return [c["name"] for c in self.catalogue().get("commands") or []]

    def describe(self, name: str) -> dict:
        for spec in self.catalogue().get("commands") or []:
            if spec["name"] == name:
                return spec
        raise CommandError(f"unknown command \"{name}\"", "unknown_command", name)

    @property
    def commands(self) -> Namespace:
        return Namespace(self._run, "", self._commands())

    def __getattr__(self, attr: str):
        if attr.startswith("_"):
            raise AttributeError(attr)
        return self.commands.__getattr__(attr)

    def __dir__(self):
        own = set(super().__dir__())
        try:
            return sorted(own | set(self._commands()))
        except FormShotError:
            return sorted(own)

    def guide(self, page: str | None = None):
        return self.request("guide", **({"page": page} if page else {}))

    def on(self, event: str, callback=None):
        def register(fn):
            self._handlers.setdefault(event, []).append(fn)
            wanted = set(EVENTS) if event == "*" else {event}
            if not wanted <= self._subscribed:
                self.subscribe(wanted)
            return fn
        return register(callback) if callback is not None else register

    def off(self, event: str, callback=None) -> None:
        if callback is None:
            self._handlers.pop(event, None)
        elif callback in self._handlers.get(event, []):
            self._handlers[event].remove(callback)

    def subscribe(self, events) -> None:
        wanted = self._subscribed | set(events)
        self.request("events", subscribe=sorted(wanted))
        self._subscribed = wanted
        if self._events_thread is None:
            self._events_thread = threading.Thread(target=self._deliver, name="formshot-events", daemon=True)
            self._events_thread.start()

    def _deliver(self) -> None:
        while True:
            item = self._events.get()
            if item is _SKIP:
                return
            event, data = item
            for fn in list(self._handlers.get(event, [])) + list(self._handlers.get("*", [])):
                try:
                    fn(Event(event, data))
                except Exception as error:
                    print(f"[formshot] the {event} handler {getattr(fn, '__name__', fn)} failed: {error!r}", file=sys.stderr)

    def wait_for(self, event: str, timeout: float | None = None, where=None) -> "Event":
        box: queue.Queue = queue.Queue()

        def catch(ev):
            if where is None or where(ev):
                box.put(ev)
        self.on(event, catch)
        try:
            return box.get(timeout=timeout)
        except queue.Empty:
            raise FormShotError(f"no {event} event within {timeout} s", "timeout") from None
        finally:
            self.off(event, catch)

    @property
    def link(self) -> "LinkAccess":
        return LinkAccess(self)


class LinkAccess:
    def __init__(self, client):
        self._client = client

    def __call__(self, source: str) -> Link:
        return Link(self._client, source)

    def __getattr__(self, attr: str):
        if attr.startswith("_"):
            raise AttributeError(attr)
        return self._client.commands.__getattr__("link").__getattr__(attr)


class Event(dict):
    def __init__(self, name: str, data: dict):
        super().__init__(data if isinstance(data, dict) else {"value": data})
        self.name = name

    def __repr__(self) -> str:
        return f"<formshot event {self.name} {dict.__repr__(self)}>"


def _key(ident):
    return json.dumps(ident)


def connect(port: int | None = None, token: str | None = None, name: str = "python", timeout: float | None = None) -> Client:
    return Client(port=port, token=token, name=name, timeout=timeout)
