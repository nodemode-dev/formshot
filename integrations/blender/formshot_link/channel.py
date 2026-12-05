"""The scripting channel client of the live link: discovery file, loopback socket, JSON lines."""

import itertools
import json
import os
import queue
import socket
import threading

PROTOCOL = 1
MAX_LINE = 64 * 1024 * 1024
HOST = "127.0.0.1"


class ChannelError(Exception):
    def __init__(self, code, message):
        super().__init__(message)
        self.code = code
        self.message = message


def home_folder():
    return os.environ.get("FORMSHOT_HOME") or os.path.expanduser("~")


def discovery_path(home=None):
    return os.path.join(home or home_folder(), ".formshot", "scripting.json")


def read_discovery(path=None):
    path = path or discovery_path()
    try:
        with open(path, "r", encoding="utf-8") as handle:
            info = json.load(handle)
    except FileNotFoundError:
        raise ChannelError("not_running", "FormShot is not running (no discovery file at %s)" % path)
    except (OSError, ValueError) as exc:
        raise ChannelError("bad_discovery", "The discovery file %s cannot be read: %s" % (path, exc))
    if not isinstance(info, dict) or info.get("protocol") != PROTOCOL:
        raise ChannelError("protocol", "The discovery file speaks another protocol than %d" % PROTOCOL)
    port, token = info.get("port"), info.get("token")
    if not isinstance(port, int) or not 0 < port < 65536 or not isinstance(token, str) or not token:
        raise ChannelError("bad_discovery", "The discovery file has no usable port or token")
    return info


class Channel:
    def __init__(self, info, on_event=None, on_closed=None):
        self.port = info["port"]
        self._token = info["token"]
        self.info = {k: v for k, v in info.items() if k != "token"}
        self.on_event = on_event
        self.on_closed = on_closed
        self._ids = itertools.count(1)
        self._pending = {}
        self._lock = threading.Lock()
        self._outbox = queue.Queue()
        self._sock = None
        self._closed = threading.Event()
        self.error = None

    @property
    def connected(self):
        return self._sock is not None and not self._closed.is_set()

    def connect(self, timeout=3.0):
        try:
            sock = socket.create_connection((HOST, self.port), timeout=timeout)
        except OSError as exc:
            raise ChannelError("unreachable", "FormShot does not answer on %s:%d (%s)" % (HOST, self.port, exc))
        sock.settimeout(None)
        sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
        self._sock = sock
        threading.Thread(target=self._read_loop, name="formshot-link-read", daemon=True).start()
        threading.Thread(target=self._write_loop, name="formshot-link-write", daemon=True).start()
        return self

    def encode(self, op, fields, request_id):
        message = {"id": request_id, "token": self._token, "op": op}
        message.update(fields or {})
        line = json.dumps(message, separators=(",", ":"), ensure_ascii=False).encode("utf-8") + b"\n"
        if len(line) > MAX_LINE:
            raise ChannelError("too_large", "The message is %d MiB, over the channel's 64 MiB line limit" % (len(line) >> 20))
        return line

    def request(self, op, fields=None, on_reply=None):
        if not self.connected:
            raise ChannelError("closed", self.error or "Not connected to FormShot")
        request_id = next(self._ids)
        line = self.encode(op, fields, request_id)
        with self._lock:
            self._pending[request_id] = on_reply
        self._outbox.put(line)
        return request_id

    def call(self, op, fields=None, timeout=10.0):
        done = threading.Event()
        box = {}

        def reply(result, error):
            box["result"], box["error"] = result, error
            done.set()

        self.request(op, fields, reply)
        if not done.wait(timeout):
            raise ChannelError("timeout", "FormShot did not answer %s within %g s" % (op, timeout))
        if box["error"] is not None:
            raise ChannelError(box["error"].get("code", "error"), box["error"].get("message", ""))
        return box["result"]

    def close(self, reason=None):
        if self._closed.is_set():
            return
        self.error = self.error or reason
        self._closed.set()
        self._outbox.put(None)
        sock, self._sock = self._sock, None
        if sock is not None:
            try:
                sock.shutdown(socket.SHUT_RDWR)
            except OSError:
                pass
            sock.close()
        with self._lock:
            pending, self._pending = self._pending, {}
        failure = {"code": "closed", "message": self.error or "The connection to FormShot closed"}
        for callback in pending.values():
            if callback:
                callback(None, failure)
        if self.on_closed:
            self.on_closed(self.error)

    def _write_loop(self):
        while True:
            line = self._outbox.get()
            if line is None or self._closed.is_set():
                return
            try:
                self._sock.sendall(line)
            except (OSError, AttributeError) as exc:
                self.close("Sending to FormShot failed: %s" % exc)
                return

    def _read_loop(self):
        sock = self._sock
        try:
            stream = sock.makefile("rb")
            while not self._closed.is_set():
                line = stream.readline(MAX_LINE + 1)
                if not line:
                    break
                if len(line) > MAX_LINE:
                    self.error = "FormShot sent a line over 64 MiB"
                    break
                try:
                    message = json.loads(line)
                except ValueError:
                    continue
                self._dispatch(message)
        except OSError as exc:
            self.error = self.error or "The connection to FormShot failed: %s" % exc
        self.close("FormShot closed the connection")

    def _dispatch(self, message):
        if not isinstance(message, dict):
            return
        if "event" in message and "id" not in message:
            if self.on_event:
                self.on_event(message.get("event"), message.get("data") or {})
            return
        with self._lock:
            callback = self._pending.pop(message.get("id"), None)
        if callback is None:
            return
        error = message.get("error")
        if error is not None and not isinstance(error, dict):
            error = {"code": "error", "message": str(error)}
        callback(message.get("result"), error)
