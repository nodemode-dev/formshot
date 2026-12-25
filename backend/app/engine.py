import base64
import binascii
import itertools
import json
import os
import queue
import struct
import subprocess
import sys
import threading
import time
from pathlib import Path

from app.agent import config, events

BINARY = "formshot-engine" + (".exe" if os.name == "nt" else "")
NOT_BUILT = ("The FormShot engine is not built: neither the fsh_py module nor the formshot-engine program was found. "
             "Build it with cargo build -p fsh-cli in native/, or set FORMSHOT_ENGINE to the program's path.")
PNG = b"\x89PNG\r\n\x1a\n"
FRAME_KEYS = ("png_base64", "png", "image")
MESH_MAGIC = b"FSHM"
MESH_VERSION = 1
ZIP_MAGIC = b"PK\x03\x04"
JOURNAL_FOLDER = "sessions"
TAIL = 20
SLOW_FACTOR = 5
HUNG_AFTER = 3600.0
DEVICE_KEY = "device"
QUALITY_KEY = "viewportQuality"
ADAPTIVE_KEY = "adaptiveSampling"
CORRECTIVES_ARG = "mhr_correctives"
QUALITIES = ("smooth", "balanced", "sharp")


class EngineUnavailable(RuntimeError):
    pass


class EngineError(RuntimeError):
    def __init__(self, message: str, status: int = 422, code: str | None = None) -> None:
        super().__init__(message)
        self.status = status
        self.code = code


def timeout() -> float:
    raw = config.env("ENGINE_TIMEOUT")
    try:
        return max(1.0, float(raw)) if raw else 120.0
    except ValueError:
        return 120.0


def journal_dir() -> Path:
    return config.data_dir() / JOURNAL_FOLDER


def candidates() -> list[Path]:
    places: list[Path] = []
    chosen = config.env("ENGINE")
    if chosen:
        places.append(Path(chosen).expanduser())
    unpacked = getattr(sys, "_MEIPASS", None)
    if unpacked:
        places.append(Path(unpacked) / BINARY)
        places.append(Path(sys.executable).resolve().parent / BINARY)
    roots = [config.REPO_DIR / "native" / "target"]
    if os.environ.get("CARGO_TARGET_DIR"):
        roots.append(Path(os.environ["CARGO_TARGET_DIR"]).expanduser())
    for root in roots:
        places += [root / "release" / BINARY, root / "debug" / BINARY]
    return places


def locate() -> Path | None:
    own = Path(sys.executable).resolve()
    for place in candidates():
        if place.is_file() and os.access(place, os.X_OK) and place.resolve() != own:
            return place
    return None


def parse(text, what: str):
    try:
        return json.loads(text)
    except (TypeError, ValueError) as error:
        raise EngineError(f"The engine answered {what} with something that is not JSON: {error}", 502) from None


class Binding:
    kind = "binding"

    def __init__(self, module) -> None:
        self.module = module
        try:
            self.session = module.Session(str(journal_dir()))
        except TypeError:
            self.session = module.Session()
        self.path = getattr(module, "__file__", "") or ""

    def catalogue(self):
        try:
            return parse(self.module.catalogue(), "catalogue")
        except EngineError:
            raise
        except Exception as error:
            raise EngineError(f"The engine could not list its commands: {error}") from None

    def dispatch(self, name: str, args: dict):
        try:
            text = self.session.dispatch(name, json.dumps(args))
        except Exception as error:
            raise EngineError(str(error) or f"{name} failed") from None
        return parse(text, name)

    def close(self) -> None:
        self.session = None


class Process:
    kind = "process"

    def __init__(self, path: Path) -> None:
        self.path = str(path)
        self.proc: subprocess.Popen | None = None
        self.lines: queue.Queue = queue.Queue()
        self.tail: list[str] = []
        self.ids = itertools.count(1)
        self.listed = None
        self.applying = False
        self.meta = None
        self.stuck: float | None = None

    def _start(self) -> subprocess.Popen:
        if self.proc is not None and self.proc.poll() is None:
            return self.proc
        self.lines = queue.Queue()
        self.tail = []
        self.stuck = None
        try:
            proc = subprocess.Popen([self.path, "dispatch", "--journal", str(journal_dir())], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                    text=True, encoding="utf-8", errors="replace", bufsize=1, cwd=str(config.data_dir()))
        except OSError as error:
            raise EngineUnavailable(f"The engine program {self.path} could not start: {error.strerror or error}") from None
        lines = self.lines
        tail = self.tail

        def read() -> None:
            for line in proc.stdout:
                lines.put(line)
            lines.put(None)

        def drain() -> None:
            for line in proc.stderr:
                tail.append(line.rstrip())
                del tail[:-TAIL]

        threading.Thread(target=read, name="formshot-engine-out", daemon=True).start()
        threading.Thread(target=drain, name="formshot-engine-err", daemon=True).start()
        self.proc = proc
        return proc

    def _stopped(self) -> EngineError:
        said = f": {self.tail[-1]}" if self.tail else ""
        code = self.proc.poll() if self.proc is not None else None
        return EngineError(f"The engine program stopped (exit code {code}){said}", 502)

    def catalogue(self):
        if self.listed is not None:
            return self.listed
        try:
            out = subprocess.run([self.path, "catalogue"], stdin=subprocess.DEVNULL, capture_output=True, text=True, encoding="utf-8",
                                 errors="replace", timeout=timeout(), check=False)
        except subprocess.TimeoutExpired:
            raise EngineError("The engine program did not list its commands in time", 504) from None
        except OSError as error:
            raise EngineUnavailable(f"The engine program {self.path} could not start: {error.strerror or error}") from None
        if out.returncode != 0:
            last = (out.stderr.strip().splitlines() or [f"exit code {out.returncode}"])[-1]
            raise EngineError(f"The engine program could not list its commands: {last}", 502)
        self.listed = parse(out.stdout, "catalogue")
        return self.listed

    def dispatch(self, name: str, args: dict):
        fresh = self.proc is None or self.proc.poll() is not None
        proc = self._start()
        if fresh and not self.applying:
            self.applying = True
            try:
                apply_preferences(self)
            finally:
                self.applying = False
            proc = self._start()
        rid = next(self.ids)
        try:
            proc.stdin.write(json.dumps({"id": rid, "name": name, "args": args}) + "\n")
            proc.stdin.flush()
        except (OSError, ValueError):
            raise self._stopped() from None
        wait = timeout() * (SLOW_FACTOR if name.startswith("character.") else 1)
        while True:
            try:
                line = self.lines.get(timeout=wait)
            except queue.Empty:
                now = time.monotonic()
                if self.stuck is None:
                    self.stuck = now
                if now - self.stuck >= HUNG_AFTER:
                    self.close()
                    raise EngineError(f"The engine did not answer {name} and has been silent too long, so it was restarted", 504) from None
                raise EngineError(f"The engine has not answered {name} within {wait:.0f} s. It is still working; the open project is kept", 504) from None
            if line is None:
                raise self._stopped()
            self.stuck = None
            try:
                reply = json.loads(line)
            except ValueError:
                continue
            if not isinstance(reply, dict) or reply.get("id") != rid:
                continue
            self.meta = reply.get("meta")
            if "error" in reply:
                error = reply.get("error")
                message = error.get("message") if isinstance(error, dict) else str(error)
                code = error.get("code") if isinstance(error, dict) else None
                raise EngineError(str(message or f"{name} failed"), code=code if isinstance(code, str) else None)
            return reply.get("result")

    def close(self) -> None:
        proc, self.proc = self.proc, None
        if proc is None:
            return
        try:
            proc.stdin.close()
        except (OSError, ValueError):
            pass
        try:
            proc.wait(timeout=3)
        except subprocess.TimeoutExpired:
            proc.kill()


def render_preferences() -> dict:
    from app import settings

    stored = settings.read().get("render")
    return stored if isinstance(stored, dict) else {}


def with_choice(name: str, args: dict | None) -> dict:
    args = args or {}
    if not name.startswith("character."):
        return args
    from app import settings

    args = {k: v for k, v in args.items() if k != CORRECTIVES_ARG}
    return {**args, CORRECTIVES_ARG: True} if settings.mhr_correctives() else args


def apply_preferences(transport) -> list[str]:
    prefs = render_preferences()
    calls = []
    device = prefs.get(DEVICE_KEY)
    if isinstance(device, str) and device and device != "cpu":
        calls.append(("render.set_device", {"id": device}))
    viewport = {}
    if prefs.get(QUALITY_KEY) in QUALITIES:
        viewport["quality"] = prefs[QUALITY_KEY]
    if isinstance(prefs.get(ADAPTIVE_KEY), bool):
        viewport["adaptive"] = prefs[ADAPTIVE_KEY]
    if viewport:
        calls.append(("render.viewport", viewport))
    applied = []
    for name, args in calls:
        try:
            transport.dispatch(name, args)
            applied.append(name)
        except (EngineError, EngineUnavailable):
            continue
    return applied


def change_event(name: str) -> str:
    if name.startswith(("file.", "document.")):
        return "document.changed"
    if name.startswith("selection."):
        return "selection.changed"
    if name.startswith("history."):
        return "history.changed"
    return "scene.changed"


class Engine:
    def __init__(self) -> None:
        self.lock = threading.Lock()
        self.transport: Binding | Process | None = None
        self.reason = ""

    def _connect(self) -> Binding | Process:
        if self.transport is not None:
            return self.transport
        try:
            import fsh_py
        except ImportError:
            fsh_py = None
        if fsh_py is not None:
            try:
                self.transport = Binding(fsh_py)
                apply_preferences(self.transport)
                return self.transport
            except Exception as error:
                self.reason = f"The fsh_py module was found but could not open a session: {error}"
        found = locate()
        if found is not None:
            self.transport = Process(found)
            return self.transport
        raise EngineUnavailable(self.reason or NOT_BUILT)

    def available(self) -> bool:
        try:
            with self.lock:
                self._connect()
        except EngineUnavailable:
            return False
        return True

    def describe(self) -> dict:
        try:
            with self.lock:
                transport = self._connect()
        except EngineUnavailable as error:
            return {"available": False, "transport": None, "path": None, "reason": str(error)}
        return {"available": True, "transport": transport.kind, "path": transport.path, "reason": ""}

    def catalogue(self):
        with self.lock:
            return self._connect().catalogue()

    def dispatch(self, name: str, args: dict | None = None):
        with self.lock:
            return self._connect().dispatch(name, with_choice(name, args))

    def dispatch_meta(self, name: str, args: dict | None = None):
        with self.lock:
            transport = self._connect()
            result = transport.dispatch(name, with_choice(name, args))
            return result, getattr(transport, "meta", None)

    def dispatch_outside(self, name: str, args: dict | None, source: str):
        result = self.dispatch(name, args)
        failed = isinstance(result, dict) and result.get("ok") is False
        if not failed and not self.read_only(name):
            reply = result if isinstance(result, dict) else {}
            events.publish(change_event(name), source=source, command=name, change=reply.get("change"), revision=reply.get("revision"))
        return result

    def read_only(self, name: str) -> bool:
        try:
            listed = self.catalogue()
        except (EngineUnavailable, EngineError):
            return False
        commands = listed.get("commands") if isinstance(listed, dict) else listed
        for item in commands if isinstance(commands, list) else []:
            if isinstance(item, dict) and name in (item.get("name"), item.get("id")):
                hints = item.get("annotations") if isinstance(item.get("annotations"), dict) else {}
                return bool(hints.get("readOnlyHint") or item.get("readOnly"))
        return False

    def close(self) -> None:
        with self.lock:
            transport, self.transport = self.transport, None
        if transport is not None:
            transport.close()


def frame_bytes(value) -> bytes | None:
    if isinstance(value, dict):
        if value.get("ok") is False:
            return None
        for key in FRAME_KEYS:
            data = value.get(key)
            if isinstance(data, str) and data:
                if data.startswith("data:"):
                    data = data.split(",", 1)[-1]
                try:
                    raw = base64.b64decode(data, validate=True)
                except (binascii.Error, ValueError):
                    continue
                if raw.startswith(PNG):
                    return raw
        for key in ("result", "frame"):
            if isinstance(value.get(key), dict):
                found = frame_bytes(value[key])
                if found is not None:
                    return found
    return None


def mesh_bytes(value) -> bytes:
    if not isinstance(value, dict):
        raise EngineError("The engine answered scene.mesh_data without a mesh", 502)
    try:
        positions = base64.b64decode(value.get("positions_b64") or "", validate=True)
        normals = base64.b64decode(value.get("normals_b64") or "", validate=True)
        indices = base64.b64decode(value.get("indices_b64") or "", validate=True)
    except (binascii.Error, ValueError, TypeError):
        raise EngineError("The engine answered scene.mesh_data with arrays that are not base64", 502) from None
    vertices, count = len(positions) // 12, len(indices) // 4
    if len(positions) % 12 or len(normals) != len(positions) or len(indices) % 4:
        raise EngineError("The engine answered scene.mesh_data with arrays of mismatched sizes", 502)
    return MESH_MAGIC + struct.pack("<III", MESH_VERSION, vertices, count) + positions + normals + indices


def snapshot_bytes(value) -> bytes:
    data = value.get("fshot_b64") if isinstance(value, dict) else None
    if not isinstance(data, str) or not data:
        raise EngineError("The engine answered file.snapshot without project bytes", 502)
    try:
        raw = base64.b64decode(data, validate=True)
    except (binascii.Error, ValueError):
        raise EngineError("The engine answered file.snapshot with bytes that are not base64", 502) from None
    if not raw.startswith(ZIP_MAGIC):
        raise EngineError("The engine answered file.snapshot with bytes that are not a .fshot project", 502)
    return raw


engine = Engine()
