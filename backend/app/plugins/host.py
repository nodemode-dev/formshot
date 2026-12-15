import hashlib
import json
import os
import queue
import shutil
import subprocess
import sys
import threading
import time
from collections import deque
from pathlib import Path

from app import android, scripting
from app.agent import config, events
from app.plugins import manifest

LOG_LINES = 500
LINE_LIMIT = 64 * 1024 * 1024
TEXT_LIMIT = 4000
STOP_WAIT = 3.0
CODE_SUFFIXES = (".py", ".pyw")
STATES = ("stopped", "starting", "running", "crashed", "needs_permission", "refused")
BUS = {
    "selection.changed": "selection",
    "selection": "selection",
    "document.saved": "saved",
    "saved": "saved",
    "document.opened": "opened",
    "opened": "opened",
    "handoff.opened": "opened",
    "document.imported": "imported",
    "imported": "imported",
    "render.finished": "render_finished",
    "render_finished": "render_finished",
}
_lock = threading.RLock()


def home() -> Path:
    raw = os.environ.get("FORMSHOT_HOME", "").strip()
    return Path(raw).expanduser() if raw else Path.home()


def _private(path: Path) -> Path:
    path.mkdir(mode=0o700, parents=True, exist_ok=True)
    try:
        os.chmod(path, 0o700)
    except OSError:
        pass
    return path


def base_dir() -> Path:
    return _private(home() / ".formshot")


def plugins_dir() -> Path:
    base_dir()
    return _private(home() / ".formshot" / "plugins")


def data_dir(pid: str) -> Path:
    base_dir()
    _private(home() / ".formshot" / "plugin-data")
    return _private(home() / ".formshot" / "plugin-data" / pid)


def state_path() -> Path:
    return base_dir() / "plugin-state.json"


def examples_dir() -> Path | None:
    raw = config.env("PLUGIN_EXAMPLES")
    places = [Path(raw).expanduser()] if raw else []
    unpacked = getattr(sys, "_MEIPASS", None)
    if unpacked:
        places.append(Path(unpacked) / "plugins")
    places.append(config.REPO_DIR / "plugins")
    return next((p for p in places if p.is_dir()), None)


def python_dir() -> Path | None:
    places = []
    unpacked = getattr(sys, "_MEIPASS", None)
    if unpacked:
        places.append(Path(unpacked) / "python")
    places.append(config.REPO_DIR / "python")
    return next((p for p in places if (p / "formshot" / "plugin_host.py").is_file()), None)


def python_program() -> str | None:
    raw = config.env("PLUGIN_PYTHON")
    if raw:
        return raw
    found = shutil.which("python3") or shutil.which("python")
    if found:
        return found
    return None if getattr(sys, "frozen", False) else sys.executable


def user_materials() -> Path | None:
    raw = os.environ.get("FORMSHOT_USER_DATA", "").strip()
    if raw:
        root = Path(raw)
    elif os.name == "nt":
        appdata = os.environ.get("APPDATA", "").strip()
        root = Path(appdata) if appdata else Path.home() / "AppData" / "Roaming"
    elif sys.platform == "darwin":
        root = Path.home() / "Library" / "Application Support"
    else:
        xdg = os.environ.get("XDG_DATA_HOME", "").strip()
        root = Path(xdg) if xdg and Path(xdg).is_absolute() else Path.home() / ".local" / "share"
    return root / "formshot" / "library" / "materials"


def code_hash(folder: Path) -> str:
    digest = hashlib.sha256()
    files = sorted(p for p in folder.rglob("*") if p.is_file() and "__pycache__" not in p.parts
                   and (p.suffix in CODE_SUFFIXES or p.name == manifest.FILE))
    for path in files:
        digest.update(path.relative_to(folder).as_posix().encode("utf-8") + b"\0")
        digest.update(hashlib.sha256(path.read_bytes()).digest())
    return digest.hexdigest()


def load_state() -> dict:
    try:
        value = json.loads(state_path().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return value if isinstance(value, dict) else {}


def save_state(state: dict) -> None:
    path = state_path()
    part = path.with_name(path.name + ".part")
    fd = os.open(part, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w", encoding="utf-8") as handle:
        json.dump(state, handle, indent=1)
    part.replace(path)
    try:
        os.chmod(path, 0o600)
    except OSError:
        pass


def discovery() -> dict | None:
    path = base_dir() / "scripting.json"
    try:
        info = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    if not isinstance(info, dict) or not isinstance(info.get("port"), int) or not isinstance(info.get("token"), str):
        return None
    return info


class Process:
    def __init__(self, plugin: "Plugin", folder: Path) -> None:
        self.plugin = plugin
        self.folder = folder
        self.outbox: queue.Queue = queue.Queue()
        self.stopping = False
        self.proc: subprocess.Popen | None = None

    def start(self) -> None:
        if android.on():
            raise RuntimeError(android.PLUGINS)
        program = python_program()
        where = python_dir()
        if program is None:
            raise RuntimeError("No Python 3 was found on this computer to run the plugin's code")
        if where is None:
            raise RuntimeError("FormShot's Python package (python/formshot/plugin_host.py) was not found beside the service")
        env = dict(os.environ)
        for name in ("FORMSHOT_SCRIPTING_PORT", "FORMSHOT_SCRIPTING_TOKEN"):
            env.pop(name, None)
        found = discovery()
        if found:
            env["FORMSHOT_SCRIPTING_PORT"] = str(found["port"])
            env["FORMSHOT_SCRIPTING_TOKEN"] = found["token"]
        data = data_dir(self.plugin.id)
        env["FORMSHOT_PLUGIN_ID"] = self.plugin.id
        env["FORMSHOT_PLUGIN_DATA"] = str(data)
        options = {}
        if os.name == "nt":
            options["creationflags"] = getattr(subprocess, "CREATE_NO_WINDOW", 0)
        self.proc = subprocess.Popen([program, "-I", str(where / "formshot" / "plugin_host.py"), str(self.folder)],
                                     stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
                                     cwd=str(data), env=env, **options)
        self.send({"type": "start", "plugin": self.plugin.manifest, "data": str(data)})
        for target, name in ((self._write, "in"), (self._read, "out"), (self._errors, "err")):
            threading.Thread(target=target, name=f"plugin-{self.plugin.id}-{name}", daemon=True).start()

    def send(self, message: dict) -> None:
        self.outbox.put(message)

    def _write(self) -> None:
        proc = self.proc
        while proc is not None:
            message = self.outbox.get()
            if message is None:
                break
            try:
                proc.stdin.write((json.dumps(message, separators=(",", ":"), default=str) + "\n").encode("utf-8"))
                proc.stdin.flush()
            except (OSError, ValueError):
                break
        try:
            proc.stdin.close()
        except (OSError, ValueError):
            pass

    def _read(self) -> None:
        proc = self.proc
        for line in iter(lambda: proc.stdout.readline(LINE_LIMIT + 1), b""):
            if len(line) > LINE_LIMIT:
                self.plugin.log("error", "The plugin sent a line over 64 MiB; the rest was dropped")
                break
            try:
                message = json.loads(line)
            except ValueError:
                self.plugin.log("info", line.decode("utf-8", "replace").rstrip())
                continue
            if isinstance(message, dict):
                self.plugin.receive(self, message)
        code = proc.wait()
        self.plugin.exited(self, code)

    def _errors(self) -> None:
        proc = self.proc
        for line in iter(proc.stderr.readline, b""):
            self.plugin.log("error", line.decode("utf-8", "replace").rstrip())

    def stop(self) -> None:
        self.stopping = True
        proc = self.proc
        self.outbox.put(None)
        if proc is None:
            return
        try:
            proc.wait(STOP_WAIT)
            return
        except subprocess.TimeoutExpired:
            proc.terminate()
        try:
            proc.wait(STOP_WAIT)
        except subprocess.TimeoutExpired:
            proc.kill()
            proc.wait()


class Plugin:
    def __init__(self, pid: str) -> None:
        self.id = pid
        self.manifest: dict = {}
        self.state = "stopped"
        self.reason = ""
        self.lines: deque = deque(maxlen=LOG_LINES)
        self.process: Process | None = None
        self.panels: dict[str, dict] = {}

    def set_state(self, state: str, reason: str = "") -> None:
        with _lock:
            changed = (state, reason) != (self.state, self.reason)
            self.state, self.reason = state, reason
        if changed:
            events.publish("plugin.state", id=self.id, state=state, reason=reason)

    def log(self, level: str, text: str) -> None:
        level = level if level in ("debug", "info", "warning", "error") else "info"
        text = str(text)[:TEXT_LIMIT]
        if not text:
            return
        self.lines.append({"t": round(time.time(), 3), "level": level, "text": text})
        events.publish("plugin.log", id=self.id, level=level, text=text)

    def values(self, panel_id: str) -> dict:
        panel = next((p for p in self.manifest.get("panels", []) if p["id"] == panel_id), None)
        if panel is None:
            return {}
        stored = self.panels.setdefault(panel_id, {})
        out = {}
        for field in panel["fields"]:
            if field["kind"] in ("label", "button"):
                continue
            out[field["id"]] = stored.get(field["id"], manifest.initial(field))
        return out

    def receive(self, process: Process, message: dict) -> None:
        if process is not self.process:
            return
        kind = message.get("type")
        if kind == "ready":
            self.set_state("running")
        elif kind == "log":
            self.log(str(message.get("level") or "info"), message.get("text", ""))
        elif kind == "toast":
            text = str(message.get("text") or "")[:TEXT_LIMIT]
            if text:
                events.publish("plugin.toast", id=self.id, text=text)
        elif kind == "panel_values":
            panel_id = message.get("panel")
            values = message.get("values")
            known = next((p for p in self.manifest.get("panels", []) if p["id"] == panel_id), None)
            if known is None or not isinstance(values, dict):
                self.log("warning", f"panel_values names no panel of this plugin: {panel_id!r}")
                return
            ids = {f["id"] for f in known["fields"] if f["kind"] not in ("label", "button")}
            with _lock:
                self.panels.setdefault(panel_id, {}).update({k: v for k, v in values.items() if k in ids})
            registry.remember_panels(self)
            events.publish("plugin.panel", id=self.id, panel=panel_id, values=self.values(panel_id))
        else:
            self.log("warning", f"The plugin sent an unknown message type {kind!r}")

    def exited(self, process: Process, code: int) -> None:
        if process is not self.process:
            return
        self.process = None
        if process.stopping:
            if self.state not in ("refused", "needs_permission"):
                self.set_state("stopped")
            return
        self.log("error", f"The plugin's process ended with exit code {code}")
        self.set_state("crashed", f"The plugin's process ended with exit code {code}")

    def send(self, message: dict) -> bool:
        process = self.process
        if process is None:
            return False
        process.send(message)
        return True


class Registry:
    def __init__(self) -> None:
        self.plugins: dict[str, Plugin] = {}
        self.state: dict = {}
        self.listening = False

    def load(self) -> None:
        with _lock:
            self.state = load_state()
            for pid, entry in self.state.items():
                if isinstance(entry, dict) and isinstance(entry.get("panels"), dict):
                    self.get(pid).panels = {k: dict(v) for k, v in entry["panels"].items() if isinstance(v, dict)}
        if not self.listening:
            scripting.listen(self.bus)
            self.listening = True

    def get(self, pid: str) -> Plugin:
        with _lock:
            if pid not in self.plugins:
                self.plugins[pid] = Plugin(pid)
            return self.plugins[pid]

    def entry(self, pid: str) -> dict:
        with _lock:
            value = self.state.get(pid)
            if not isinstance(value, dict):
                value = self.state[pid] = {}
            return value

    def write(self) -> None:
        with _lock:
            save_state(self.state)

    def remember_panels(self, plugin: Plugin) -> None:
        with _lock:
            self.entry(plugin.id)["panels"] = plugin.panels
            self.write()

    def user_folder(self, pid: str) -> Path | None:
        if not manifest.ID.match(pid or ""):
            return None
        folder = plugins_dir() / pid
        return folder if folder.is_dir() and not folder.is_symlink() else None

    def example_folder(self, pid: str) -> Path | None:
        root = examples_dir()
        if root is None or pid == "template" or not manifest.ID.match(pid or ""):
            return None
        folder = root / pid
        return folder if folder.is_dir() and not folder.is_symlink() else None

    def scan(self) -> list[tuple[str, Path, str]]:
        found: dict[str, tuple[str, Path, str]] = {}
        root = examples_dir()
        if root is not None:
            for folder in sorted(root.iterdir()):
                if folder.is_dir() and not folder.is_symlink() and folder.name != "template" and (folder / manifest.FILE).is_file():
                    found[folder.name] = (folder.name, folder, "example")
        for folder in sorted(plugins_dir().iterdir()):
            if folder.is_dir() and not folder.is_symlink() and not folder.name.startswith("."):
                found[folder.name] = (folder.name, folder, "user")
        return sorted(found.values())

    def describe(self, pid: str, folder: Path, source: str) -> dict:
        plugin = self.get(pid)
        try:
            plugin.manifest = manifest.load(folder, pid)
            problem = ""
        except manifest.Invalid as error:
            plugin.manifest = {}
            problem = f"{manifest.FILE}: {error}"
            if source == "user" and plugin.state != "refused":
                plugin.set_state("refused", problem)
        m = plugin.manifest
        enabled = source == "user" and bool(self.entry(pid).get("enabled")) and not problem
        state, reason = plugin.state, plugin.reason
        if source == "example":
            state, reason = ("refused", problem) if problem else ("stopped", "")
        elif problem:
            state, reason = "refused", problem
        out = {"id": pid, "name": m.get("name", pid), "version": m.get("version", ""), "description": m.get("description", ""),
               "enabled": enabled, "state": state, "commands": m.get("commands", []), "panels": m.get("panels", []),
               "events": m.get("events", []), "has_code": "main" in m, "installed": source == "user",
               "source": "example" if source == "example" or self.entry(pid).get("origin") == "example" else "user"}
        if reason:
            out["reason"] = reason
        if m.get("author"):
            out["author"] = m["author"]
        if m.get("materials"):
            out["materials"] = len(self.entry(pid).get("presets", {})) if enabled else 0
        return out

    def listing(self) -> dict:
        return {"folder": str(plugins_dir()), "plugins": [self.describe(*item) for item in self.scan()]}

    def one(self, pid: str) -> dict | None:
        folder = self.user_folder(pid)
        if folder is not None:
            return self.describe(pid, folder, "user")
        folder = self.example_folder(pid)
        return self.describe(pid, folder, "example") if folder is not None else None

    def start(self, pid: str) -> None:
        folder = self.user_folder(pid)
        plugin = self.get(pid)
        if folder is None:
            plugin.set_state("refused", "The plugin's folder is gone")
            return
        if plugin.process is not None:
            return
        try:
            plugin.manifest = manifest.load(folder, pid)
        except manifest.Invalid as error:
            plugin.set_state("refused", f"{manifest.FILE}: {error}")
            return
        plugin.set_state("starting")
        process = Process(plugin, folder)
        plugin.process = process
        try:
            process.start()
        except (OSError, RuntimeError) as error:
            plugin.process = None
            plugin.log("error", str(error))
            plugin.set_state("crashed", str(error))
            return
        plugin.log("info", f"Started {plugin.manifest.get('name', pid)} {plugin.manifest.get('version', '')} (process {process.proc.pid})")

    def stop(self, pid: str, state: str = "stopped", reason: str = "") -> None:
        plugin = self.get(pid)
        process = plugin.process
        if process is not None:
            process.stop()
        plugin.set_state(state, reason)

    def stop_all(self) -> None:
        for plugin in list(self.plugins.values()):
            if plugin.process is not None:
                self.stop(plugin.id)

    def boot(self) -> None:
        self.load()
        for pid, folder, source in self.scan():
            if source != "user":
                continue
            info = self.describe(pid, folder, source)
            if not info["enabled"]:
                continue
            entry = self.entry(pid)
            if info["has_code"]:
                if entry.get("granted") == code_hash(folder):
                    self.start(pid)
                else:
                    entry["enabled"] = False
                    self.write()
                    self.get(pid).set_state("stopped", "The plugin's code changed since it was allowed; enable it again")
            else:
                self.get(pid).set_state("running")

    def bus(self, kind: str, payload: dict) -> None:
        if kind.startswith("plugin."):
            return
        name = BUS.get(kind)
        if name is None and kind == "script.event":
            name = BUS.get(str(payload.get("name", "")))
            payload = payload.get("data") if isinstance(payload.get("data"), dict) else {}
        if name is None:
            return
        self.deliver(name, payload)

    def deliver(self, name: str, data: dict) -> int:
        sent = 0
        for plugin in list(self.plugins.values()):
            if name in plugin.manifest.get("events", []) and plugin.state in ("starting", "running"):
                sent += plugin.send({"type": "event", "name": name, "data": data})
        return sent


registry = Registry()
