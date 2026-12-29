"""FormMaterials for the Form apps: Patina, fetched when the person asks, checked, run as a program of its own, shared by every
Form app, with the presets and the library of the Form apps. People read FormMaterials everywhere; Patina only in the credit.

A family file, the same bytes in FormSurface, FormSculpt, FormShot and FormCraft. Never edit it in one app: change it in all.
Patina is Kim2091's work under the Apache License 2.0 (https://github.com/Kim2091/patina-toolset). Nothing of it is in this
repository. Standard library only."""

from __future__ import annotations

import functools
import hashlib
import json
import os
import platform
import re
import shutil
import signal
import subprocess
import sys
import tarfile
import threading
import time
import urllib.error
import urllib.request
import zipfile
from contextvars import ContextVar
from pathlib import Path

CONTRACT = "1.0.0"
VERSION = "1.1.0"
COMMIT = "57d4a6267250df38dd616475400ac840df983fdc"
TAG = f"patina-{VERSION}-{COMMIT[:7]}"
HOMEPAGE = "https://github.com/Kim2091/patina-toolset"
SOURCE_URL = f"https://codeload.github.com/Kim2091/patina-toolset/tar.gz/{COMMIT}"
TREE_SHA256 = "47b6a7c7ef0075f502f8c6fbe864b6249a123d22f487f689e3b0307a271fb46f"
UV_VERSION = "0.11.32"
UV_BASE = f"https://github.com/astral-sh/uv/releases/download/{UV_VERSION}"
UV_FILES = {
    "aarch64-apple-darwin": ("uv-aarch64-apple-darwin.tar.gz", "ed336d0ba49db8ef89b2b41fffa372ce63bd032f22a56f001c265891aec32829"),
    "x86_64-apple-darwin": ("uv-x86_64-apple-darwin.tar.gz", "77f5ca26c0de20e992a3677a174fe1121ee25c36f9b1434a863f75bf077a05eb"),
    "x86_64-unknown-linux-gnu": ("uv-x86_64-unknown-linux-gnu.tar.gz", "aab924fd522efd06f1c5f3b93a243864fc453132c94b2dc49f1371b528a4b967"),
    "aarch64-unknown-linux-gnu": ("uv-aarch64-unknown-linux-gnu.tar.gz", "4d4fa08d95b06642e5800df6a22bd71455f23f988269e18da2847971d8c0bf31"),
    "x86_64-pc-windows-msvc": ("uv-x86_64-pc-windows-msvc.zip", "acfde570451cfdb8689fa159a138ee805ba4e241c466432750302c86254b0984"),
    "aarch64-pc-windows-msvc": ("uv-aarch64-pc-windows-msvc.zip", "a7427ea0440bb826b6716d1837ff3d173b8e7d496cb09ee8f456b4e023a2fdcd"),
}
DOWNLOAD_MB = 170
PYTHON = "3.13"
AGENT = "form-patina"
CHUNK = 1 << 20
SIZES = (512, 1024, 2048, 4096)
CHANNELS = ("albedo", "normal", "roughness", "metallic", "height", "ao", "opacity", "emissive")
TOPICS = ("layers", "materials", "checks")
RENDER_SECONDS = 900
SHAPE_SECONDS = 1800
KEEP = 40
TEXT_LIMIT = 400_000
PICTURE_LIMIT = 64 * CHUNK
PICTURES = {".png": b"\x89PNG\r\n\x1a\n", ".jpg": b"\xff\xd8\xff"}
SLUG = re.compile(r"^[a-z0-9][a-z0-9-]{0,47}\Z")
KEY = re.compile(r"^[0-9a-f]{24}\Z")
FILE = re.compile(r"^[a-z0-9_-]{1,80}\.(png|json|glb)\Z")
SCAN = re.compile(r"\bscan\s*\(")
MEASURED = re.compile(r"^[a-z0-9_-]{1,60}\.measured\.pat\Z")
SHARED = "form-preset"
OURS = Path(__file__).with_name("form_presets")
PASSED_ON = (
    "PATH", "HOME", "USERPROFILE", "USERNAME", "USER", "LOGNAME", "SYSTEMROOT", "SYSTEMDRIVE", "WINDIR", "COMSPEC", "PATHEXT",
    "TEMP", "TMP", "TMPDIR", "APPDATA", "LOCALAPPDATA", "PROGRAMDATA", "PROGRAMFILES", "PROCESSOR_ARCHITECTURE", "PROCESSOR_ARCHITEW6432",
    "NUMBER_OF_PROCESSORS", "LANG", "LC_ALL", "TZ", "DISPLAY", "WAYLAND_DISPLAY", "XAUTHORITY", "XDG_RUNTIME_DIR", "XDG_CACHE_HOME",
    "XDG_CONFIG_HOME", "XDG_DATA_HOME", "XDG_DATA_DIRS", "HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "NO_PROXY", "http_proxy", "https_proxy",
    "all_proxy", "no_proxy", "SSL_CERT_FILE", "SSL_CERT_DIR", "REQUESTS_CA_BUNDLE", "UV_SYSTEM_CERTS", "UV_NATIVE_TLS",
    "VK_ICD_FILENAMES", "VK_DRIVER_FILES", "VK_ADD_DRIVER_FILES", "VK_LOADER_DRIVERS_SELECT", "PATINA_DEVICE",
)

RUNNER = '''"""Runs Patina from its source folder for the Form apps (written by form_patina.py)."""

import json
import os
import sys
import threading
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "source"))


def follow():
    """The app holds the other end of this pipe: when the app is gone, so is this program."""
    while os.read(0, 1024):
        pass
    os._exit(3)


threading.Thread(target=follow, daemon=True).start()


def use_metal():
    from patina.core import device

    def configure(_spec):
        if device._instance_configured:
            return
        from wgpu.backends.wgpu_native.extras import set_instance_extras

        set_instance_extras(backends=["Metal"])
        device._instance_configured = True

    device._configure_instance = configure


def render(recipe, out, size, name):
    from patina.cli import RecipeErrors
    from patina.core.evaluator import EvaluationError
    from patina.export import ExportError, export_material_full

    try:
        made = export_material_full(recipe, out, size=int(size), profile="png", normal="gl", name=name)
    except RecipeErrors as error:
        return {"ok": False, "diagnostics": [as_dict(d) for d in error.diagnostics]}
    except (ExportError, EvaluationError) as error:
        return {"ok": False, "diagnostics": [{"code": getattr(error, "code", "E500"), "severity": "error", "message": str(error), "hint": getattr(error, "hint", None)}]}
    material = made.material
    return {
        "ok": True,
        "files": [{"path": str(f.path), "channel": f.channel, "kind": f.kind} for f in made.files],
        "tile_size": material.get("tile_size"),
        "depth": material.get("depth"),
        "adapter": made.settings.get("adapter"),
        "diagnostics": [as_dict(w) for w in made.warnings],
    }


def as_dict(item):
    if isinstance(item, dict):
        return item
    if hasattr(item, "to_dict"):
        return item.to_dict()
    return {k: getattr(item, k, None) for k in ("code", "severity", "message", "hint", "span")}


if sys.platform == "darwin":
    use_metal()
if sys.argv[1:2] == ["form-render"]:
    print("FORM-PATINA " + json.dumps(render(*sys.argv[2:6]), default=str))
    sys.exit(0)

from patina.cli import main

sys.exit(main())
'''

PROBE = "n = fbm(freq=4, octaves=3, seed=1)\nmaterial(tile_size=1, relief=0.01, base=surface(albedo=mix(\"#804020\", \"#c0a080\", n), roughness=0.5, height=n))\n"


class PatinaError(RuntimeError):
    def __init__(self, message: str, diagnostics: list | None = None, code: int = 409):
        super().__init__(message)
        self.diagnostics = diagnostics or []
        self.code = code


_state = threading.RLock()
_one = threading.Lock()
_job = {"state": "idle", "stage": "", "fraction": 0.0, "message": ""}
_running: dict = {"process": None, "cancelled": False, "owner": None}
OWNER: ContextVar = ContextVar("form_patina_owner", default=None)


def machine() -> str:
    if sys.platform == "win32":
        name = os.environ.get("PROCESSOR_ARCHITEW6432") or os.environ.get("PROCESSOR_ARCHITECTURE") or "AMD64"
    else:
        name = platform.machine()
    return {"arm64": "aarch64", "aarch64": "aarch64", "amd64": "x86_64", "x86_64": "x86_64"}.get(name.lower(), name.lower())


def triple() -> str:
    system = {"darwin": "apple-darwin", "win32": "pc-windows-msvc"}.get(sys.platform, "unknown-linux-gnu")
    return f"{machine()}-{system}"


def _user() -> Path:
    return Path(os.environ.get("HOME") or os.environ.get("USERPROFILE") or Path.home())


def _xdg(name: str, fallback: Path) -> Path:
    value = os.environ.get(name, "").strip()
    return Path(value) if value and Path(value).is_absolute() else fallback


def home() -> Path:
    own = os.environ.get("FORM_PATINA_HOME", "").strip()
    if own:
        return Path(own).expanduser()
    if sys.platform == "darwin":
        return _user() / "Library" / "Caches" / "FormAI" / "patina"
    if sys.platform == "win32":
        return Path(os.environ.get("LOCALAPPDATA") or _user() / "AppData" / "Local") / "FormAI" / "patina"
    return _xdg("XDG_CACHE_HOME", _user() / ".cache") / "formai" / "patina"


def yours_dir() -> Path:
    own = os.environ.get("FORM_PATINA_LIBRARY", "").strip()
    if own:
        return Path(own).expanduser()
    if sys.platform == "darwin":
        return _user() / "Library" / "Application Support" / "FormAI" / "patina" / "recipes"
    if sys.platform == "win32":
        return Path(os.environ.get("APPDATA") or _user() / "AppData" / "Roaming") / "FormAI" / "patina" / "recipes"
    return _xdg("XDG_DATA_HOME", _user() / ".local" / "share") / "formai" / "patina" / "recipes"


def root() -> Path:
    return home() / TAG


def source() -> Path:
    return root() / "source"


def python() -> Path:
    return root() / "venv" / ("Scripts/python.exe" if sys.platform == "win32" else "bin/python")


def ready() -> dict | None:
    try:
        record = json.loads((root() / "ready.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    return record if isinstance(record, dict) and python().exists() else None


def supported() -> str:
    return "" if triple() in UV_FILES else f"FormMaterials has no build for this computer ({triple()})."


def status() -> dict:
    record = ready()
    with _state:
        job = dict(_job)
    return {
        "contract": CONTRACT,
        "version": VERSION,
        "homepage": HOMEPAGE,
        "licence": "Apache-2.0",
        "supported": not supported(),
        "reason": supported(),
        "installed": record is not None,
        "adapter": (record or {}).get("adapter"),
        "folder": str(root()),
        "recipes": str(yours_dir()),
        "download_mb": DOWNLOAD_MB,
        "sizes": list(SIZES),
        "job": job,
        "busy": _one.locked(),
    }


def _environment() -> dict:
    env = {k: os.environ[k] for k in PASSED_ON if k in os.environ}
    if os.environ.get("LD_LIBRARY_PATH_ORIG"):
        env["LD_LIBRARY_PATH"] = os.environ["LD_LIBRARY_PATH_ORIG"]
    env.update(
        PYTHONUTF8="1", PYTHONNOUSERSITE="1", PATINA_NO_UPDATE_CHECK="1", PATINA_BC7ENC="none",
        PATINA_CACHE_DIR=str(root() / "cache"), PATINA_SCAN_ROOT=str(root() / "no-scans"), PATINA_BLENDER=str(root() / "no-blender"),
    )
    return env


def _end(process: subprocess.Popen) -> None:
    try:
        if sys.platform == "win32":
            subprocess.run(["taskkill", "/T", "/F", "/PID", str(process.pid)], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                           stderr=subprocess.DEVNULL, creationflags=0x08000000, timeout=15)
        else:
            os.killpg(process.pid, signal.SIGKILL)
    except (OSError, subprocess.SubprocessError):
        pass
    try:
        process.kill()
    except OSError:
        pass


def _spawn(words: list[str], seconds: float, env: dict, cwd: Path) -> tuple[int, str, str]:
    own_group = {"creationflags": 0x08000000} if sys.platform == "win32" else {"start_new_session": True}
    theirs, ours = os.pipe()
    try:
        process = subprocess.Popen(words, stdin=theirs, stdout=subprocess.PIPE, stderr=subprocess.PIPE, env=env, cwd=str(cwd),
                                   text=True, encoding="utf-8", errors="replace", **own_group)
    except OSError as error:
        os.close(ours)
        raise PatinaError(f"FormMaterials could not be started ({error}).") from None
    finally:
        os.close(theirs)
    with _state:
        _running.update(process=process, cancelled=False, owner=OWNER.get())
    until = time.monotonic() + seconds
    try:
        while True:
            try:
                out, err = process.communicate(timeout=1.0)
                break
            except subprocess.TimeoutExpired:
                closing = not threading.main_thread().is_alive()
                if not closing and time.monotonic() < until:
                    continue
            _end(process)
            process.communicate()
            raise PatinaError("Stopped." if closing else f"FormMaterials did not finish within {int(seconds // 60)} minutes and was stopped.")
    finally:
        os.close(ours)
        with _state:
            stopped = _running["cancelled"]
            _running.update(process=None, cancelled=False, owner=None)
    if stopped:
        raise PatinaError("Stopped.")
    return process.returncode, out, err


def cancel(owner: object = None) -> bool:
    with _state:
        process = _running["process"]
        if process is None or (owner is not None and _running["owner"] is not owner):
            return False
        _running["cancelled"] = True
    _end(process)
    return True


def _runner(folder: Path) -> str:
    """The apps share one install and can be of different ages, so each keeps its own runner beside it."""
    path = folder / f"run-{hashlib.sha256(RUNNER.encode()).hexdigest()[:10]}.py"
    if not path.is_file():
        fresh = path.with_name(f".{path.name}.{os.getpid()}")
        fresh.write_text(RUNNER, encoding="utf-8")
        os.replace(fresh, path)
    return str(path)


def _tail(text: str) -> str:
    lines = [line.strip() for line in text.splitlines() if line.strip()]
    return lines[-1][:300] if lines else "no reason was given"


def _run(args: list[str], seconds: float = RENDER_SECONDS, wait: float = RENDER_SECONDS) -> tuple[int, str, str]:
    if ready() is None:
        raise PatinaError("FormMaterials is not on this computer yet. Open FormMaterials in the window and press Download.")
    if not _one.acquire(timeout=wait):
        raise PatinaError("FormMaterials is still busy with something else. Try again when it is done.")
    try:
        return _spawn([str(python()), "-I", _runner(root()), *args], seconds, _environment(), root())
    finally:
        _one.release()


def _json(text: str) -> dict:
    start = text.find("{")
    try:
        value = json.loads(text[start:]) if start >= 0 else None
    except ValueError:
        value = None
    if not isinstance(value, dict):
        raise PatinaError("The answer of FormMaterials could not be read.")
    return value


def _download(url: str, target: Path, report, say: str) -> str:
    digest = hashlib.sha256()
    request = urllib.request.Request(url, headers={"User-Agent": AGENT})
    try:
        with urllib.request.urlopen(request, timeout=60) as response, target.open("wb") as handle:
            total = int(response.headers.get("content-length") or 0)
            done = 0
            while block := response.read(CHUNK):
                digest.update(block)
                handle.write(block)
                done += len(block)
                report(done / total if total else 0.0, say)
    except (urllib.error.URLError, OSError, ValueError) as error:
        raise PatinaError(f"{url} could not be downloaded ({getattr(error, 'reason', error)}).") from None
    return digest.hexdigest()


def _wanted(name: str) -> bool:
    parts = name.split("/")
    if any(p in ("", ".", "..") for p in parts) or "\\" in name or ":" in name:
        return False
    if parts[0] == "patina":
        return parts[1:3] != ["mesh", "blender_worker"]
    if len(parts) == 2 and parts[0] == "presets":
        return name.endswith(".pat")
    if parts[:2] in (["docs", "cookbook"], ["examples", "shapes"]):
        return len(parts) == 3
    return name in ("LICENSE", "NOTICE", "THIRD_PARTY_NOTICES.md", "README.md", "pyproject.toml", "uv.lock")


def _unpack_source(archive: Path, target: Path) -> str:
    seen = []
    with tarfile.open(archive) as tar:
        for member in tar:
            name = member.name.partition("/")[2]
            if not member.isfile() or not _wanted(name):
                continue
            data = tar.extractfile(member).read()
            path = target / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_bytes(data)
            seen.append(f"{name}\0{hashlib.sha256(data).hexdigest()}\n")
    return hashlib.sha256("".join(sorted(seen)).encode()).hexdigest()


def _unpack_uv(archive: Path, target: Path) -> Path:
    name = "uv.exe" if sys.platform == "win32" else "uv"
    out = target / name
    if archive.suffix == ".zip":
        with zipfile.ZipFile(archive) as bundle:
            out.write_bytes(bundle.read(name))
    else:
        with tarfile.open(archive) as tar:
            inside = next((m for m in tar if m.isfile() and m.name.rsplit("/", 1)[-1] == name), None)
            if inside is None:
                raise PatinaError("uv is not in its own archive. Nothing was installed.")
            out.write_bytes(tar.extractfile(inside).read())
        out.chmod(0o755)
    return out


class _FolderLock:
    def __init__(self, path: Path):
        self.path = path

    def __enter__(self):
        self.path.parent.mkdir(parents=True, exist_ok=True)
        for _ in range(2):
            try:
                handle = os.open(self.path, os.O_CREAT | os.O_EXCL | os.O_WRONLY)
                os.write(handle, str(os.getpid()).encode())
                os.close(handle)
                return self
            except FileExistsError:
                try:
                    if time.time() - self.path.stat().st_mtime < 1800:
                        raise PatinaError("Another Form app is installing FormMaterials right now. It will be here too when that is done.")
                    self.path.unlink()
                except FileNotFoundError:
                    pass
        raise PatinaError("The folder of FormMaterials is in use. Try again in a minute.")

    def __exit__(self, *_):
        self.path.unlink(missing_ok=True)


def install(report=lambda stage, fraction, message: None) -> dict:
    if supported():
        raise PatinaError(supported())
    record = ready()
    if record is not None:
        report("done", 1.0, "FormMaterials is here.")
        return record
    base = root()
    work = home() / ".fetch"
    with _FolderLock(home() / ".installing"):
        try:
            shutil.rmtree(work, ignore_errors=True)
            shutil.rmtree(base, ignore_errors=True)
            work.mkdir(parents=True)
            base.mkdir(parents=True)
            name, want = UV_FILES[triple()]
            say = "Downloading uv, which sets up a Python of its own for FormMaterials."
            if _download(f"{UV_BASE}/{name}", work / name, lambda f, m: report("tools", f, m), say) != want:
                raise PatinaError(f"{name} does not match the SHA-256 pinned for it. Nothing was installed.")
            uv = _unpack_uv(work / name, work)
            archive = work / "patina.tar.gz"
            _download(SOURCE_URL, archive, lambda f, m: report("source", f, m), "Downloading FormMaterials.")
            report("check", 0.0, "Checking every file.")
            if _unpack_source(archive, source()) != TREE_SHA256:
                raise PatinaError("What came is not the version of FormMaterials pinned for this app. Nothing was installed.")
            report("packages", 0.0, "Setting up Python and packages.")
            env = {**_environment(), "UV_NO_CONFIG": "1", "UV_CACHE_DIR": str(work / "packages"), "UV_PYTHON_INSTALL_DIR": str(base / "python"),
                   "UV_PROJECT_ENVIRONMENT": str(base / "venv"), "UV_LINK_MODE": "copy", "UV_NO_PROGRESS": "1"}
            code, _, err = _spawn([str(uv), "sync", "--frozen", "--no-dev", "--no-install-project", "--managed-python", "--python", PYTHON,
                                   "--project", str(source())], 1800, env, base)
            if code:
                raise PatinaError(f"The packages of FormMaterials could not be set up ({_tail(err)}).")
            report("try", 0.0, "Drawing a first small picture.")
            probe = work / "probe.pat"
            probe.write_text(PROBE, encoding="utf-8")
            code, out, err = _spawn([str(python()), "-I", _runner(base), "form-render", str(probe), str(work / "probe"), "64", "probe"], 600, _environment(), base)
            made = _rendered(code, out, err)
            record = {"version": VERSION, "commit": COMMIT, "adapter": made.get("adapter"), "installed": int(time.time())}
            (base / "ready.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
        except OSError as error:
            shutil.rmtree(base, ignore_errors=True)
            raise PatinaError(f"FormMaterials could not be written to {base} ({error}).") from None
        except PatinaError:
            shutil.rmtree(base, ignore_errors=True)
            raise
        finally:
            shutil.rmtree(work, ignore_errors=True)
    report("done", 1.0, "FormMaterials is here.")
    return record


def _set(publish, state: str, stage: str, fraction: float, message: str) -> None:
    with _state:
        _job.update(state=state, stage=stage, fraction=round(max(0.0, min(1.0, fraction)), 3), message=message)
        snapshot = dict(_job)
    try:
        publish(snapshot)
    except Exception:
        pass


def start_install(publish=lambda job: None) -> dict:
    if supported():
        raise PatinaError(supported())
    with _state:
        if _job["state"] == "running":
            return dict(_job)
        _job.update(state="running", stage="tools", fraction=0.0, message="Starting.")

    def work() -> None:
        try:
            install(lambda stage, fraction, message: _set(publish, "done" if stage == "done" else "running", stage, fraction, message))
        except PatinaError as error:
            _set(publish, "failed", "", 0.0, str(error))
        except Exception as error:
            _set(publish, "failed", "", 0.0, f"FormMaterials could not be installed ({error}).")

    threading.Thread(target=work, name="patina-install", daemon=True).start()
    with _state:
        return dict(_job)


def remove() -> None:
    with _state:
        if _job["state"] == "running":
            raise PatinaError("FormMaterials is being installed. Wait until that is done.")
    if not _one.acquire(timeout=1):
        raise PatinaError("FormMaterials is working. Stop it first, or wait until it is done.")
    try:
        shutil.rmtree(root(), ignore_errors=True)
        if root().exists():
            raise PatinaError(f"{root()} could not be removed whole.")
    finally:
        _one.release()
    with _state:
        _job.update(state="idle", stage="", fraction=0.0, message="")


def slug_of(name: str) -> str:
    return re.sub(r"-+", "-", re.sub(r"[^a-z0-9]+", "-", name.lower())).strip("-")[:48].strip("-")


def _title(stem: str) -> str:
    words = re.sub(r"[_-]+", " ", stem).strip()
    return words[:1].upper() + words[1:]


def _about(path: Path) -> str:
    try:
        first = path.read_text(encoding="utf-8")[:2000].splitlines()[0]
    except (OSError, IndexError):
        return ""
    return first.lstrip("# ").strip()[:300] if first.startswith("#") else ""


def recipes() -> list[dict]:
    out = []
    mine = yours_dir()
    if mine.is_dir():
        for folder in sorted(mine.iterdir()):
            path = folder / "recipe.pat"
            if SLUG.match(folder.name) and path.is_file():
                try:
                    name = str(json.loads((folder / "about.json").read_text(encoding="utf-8")).get("name") or "")
                except (OSError, ValueError):
                    name = ""
                out.append({"id": f"yours/{folder.name}", "name": name or _title(folder.name), "about": _about(path), "yours": True,
                            "picture": (folder / "picture.png").is_file(), "original": any((folder / f"original{s}").is_file() for s in PICTURES),
                            "changed": int(path.stat().st_mtime)})
    if ready() is not None:
        out += _ours()
        for path in sorted((source() / "presets").glob("*.pat")):
            out.append({"id": f"patina/{path.stem}", "name": _title(path.stem), "about": _about(path), "yours": False, "shelf": "Classics",
                        "picture": (source() / "docs" / "cookbook" / f"{path.stem}.png").is_file(), "changed": 0})
    return out


@functools.cache
def _ours() -> list[dict]:
    """The presets that come with the app, shelf by shelf."""
    try:
        shelves = json.loads((OURS / "index.json").read_text(encoding="utf-8"))["shelves"]
        return [{"id": f"form/{stem}", "name": _title(stem), "about": about, "yours": False, "shelf": shelf, "picture": True, "changed": 0}
                for shelf, presets in shelves.items() for stem, about in presets.items()]
    except (OSError, ValueError, KeyError, AttributeError):
        return []


def _recipe_path(identity: str) -> Path:
    shelf, _, name = str(identity).partition("/")
    path = None
    if shelf == "yours" and SLUG.match(name):
        path = yours_dir() / name / "recipe.pat"
    elif shelf in ("patina", "form") and re.fullmatch(r"[a-z0-9_]{1,60}", name):
        path = (OURS if shelf == "form" else source() / "presets") / f"{name}.pat"
    elif shelf == "draft" and KEY.match(name):
        path = root() / "drafts" / name / "recipe.pat"
    if path is None or not path.is_file():
        raise PatinaError(f"There is no recipe {str(identity)[:80]!r}.", code=404)
    return path


def read_recipe(identity: str) -> dict:
    path = _recipe_path(identity)
    entry = next((r for r in recipes() if r["id"] == identity), {"id": identity, "name": _title(path.stem), "about": _about(path)})
    return {**entry, "text": path.read_text(encoding="utf-8")}


def picture(identity: str) -> Path:
    path = _recipe_path(identity)
    shown = (path.with_name("picture.png") if identity.startswith("yours/") else path.with_suffix(".webp") if identity.startswith("form/")
             else source() / "docs" / "cookbook" / f"{path.stem}.png")
    if not shown.is_file():
        raise PatinaError("That recipe has no picture yet.", code=404)
    return shown


def _checked_text(text: str) -> str:
    if not isinstance(text, str) or not text.strip():
        raise PatinaError("The recipe is empty.", code=400)
    if len(text) > TEXT_LIMIT:
        raise PatinaError("The recipe is too long.", code=400)
    if SCAN.search(text):
        raise PatinaError("scan(...) reads scanned surfaces from disk, which the Form apps do not do.", code=400)
    return text


def _measured(identity: str | None) -> list[Path]:
    return sorted(_recipe_path(identity).parent.glob("*.measured.pat")) if identity and identity.startswith(("yours/", "draft/")) else []


def _credited(text: str, identity: str | None) -> str:
    """A preset made from one of Patina's own names it, as the Apache License asks."""
    if not str(identity).startswith("patina/") or "Apache License 2.0" in text:
        return text
    first, _, rest = text.partition("\n")
    line = f"# Changed from {_title(str(identity).partition('/')[2])!r} in Patina by Kim2091, Apache License 2.0"
    return f"{first}\n{line}\n{rest}" if first.startswith("#") else f"{line}\n{text}"


def save_recipe(name: str, text: str, identity: str | None = None, measured: dict[str, str] | None = None) -> dict:
    text = _credited(_checked_text(text), identity)
    beside = {str(k): _checked_text(v) for k, v in (measured or {}).items()}
    if len(beside) > 8 or not all(MEASURED.match(k) for k in beside):
        raise PatinaError("That file is not a preset from a Form app.", code=400)
    slug = slug_of(name)
    if not slug:
        raise PatinaError("Give the recipe a name with letters or digits.", code=400)
    folder = yours_dir() / slug
    if folder.exists() and identity != f"yours/{slug}":
        raise PatinaError(f"You already have a recipe named {name.strip()[:80]}.")
    folder.mkdir(parents=True, exist_ok=True)
    for path in _measured(identity):
        if path.parent != folder:
            shutil.copyfile(path, folder / path.name)
    for file, content in beside.items():
        (folder / file).write_text(content, encoding="utf-8")
    whole = text if text.endswith("\n") else text + "\n"
    try:
        same = (folder / "recipe.pat").read_text(encoding="utf-8") == whole
    except OSError:
        same = False
    if not same:
        temporary = folder / "recipe.tmp"
        temporary.write_text(whole, encoding="utf-8")
        os.replace(temporary, folder / "recipe.pat")
        (folder / "picture.png").unlink(missing_ok=True)
    (folder / "about.json").write_text(json.dumps({**_noted(folder), "name": name.strip()[:80]}, ensure_ascii=False) + "\n", encoding="utf-8")
    return read_recipe(f"yours/{slug}")


def _noted(folder: Path) -> dict:
    try:
        kept = json.loads((folder / "about.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return kept if isinstance(kept, dict) else {}


def rename_recipe(identity: str, name: str) -> dict:
    if not str(identity).startswith("yours/"):
        raise PatinaError("Only your own presets can be renamed.", code=400)
    folder, slug = _recipe_path(identity).parent, slug_of(name)
    if not slug:
        raise PatinaError("Give the recipe a name with letters or digits.", code=400)
    target = yours_dir() / slug
    if target != folder:
        if target.exists():
            raise PatinaError(f"You already have a recipe named {name.strip()[:80]}.")
        folder.rename(target)
    (target / "about.json").write_text(json.dumps({**_noted(target), "name": name.strip()[:80]}, ensure_ascii=False) + "\n", encoding="utf-8")
    return read_recipe(f"yours/{slug}")


def share_recipe(identity: str) -> dict:
    """One file to give to someone else; `take_recipe` reads it on any computer with a Form app."""
    recipe = read_recipe(identity)
    return {"format": SHARED, "version": 1, "name": recipe["name"], "recipe": recipe["text"],
            "measured": {p.name: p.read_text(encoding="utf-8") for p in _measured(identity)}}


def take_recipe(data: str, name: str) -> dict:
    """A shared preset, or the plain text of a recipe, as one of the person's own; a taken name gets a number."""
    measured: dict = {}
    if data.lstrip().startswith("{"):
        try:
            held = json.loads(data)
            text, name, measured = held["recipe"], str(held.get("name") or name), held.get("measured") or {}
        except (ValueError, KeyError, TypeError):
            held = {}
        if held.get("format") != SHARED or not isinstance(measured, dict):
            raise PatinaError("That file is not a preset from a Form app.", code=400)
    else:
        text = data
    name = name.strip()[:74] or "Preset"
    names, n = name, 2
    while (yours_dir() / (slug_of(names) or "-")).exists():
        names, n = f"{name} {n}", n + 1
    return save_recipe(names, text, None, measured)


def delete_recipe(identity: str) -> None:
    if not str(identity).startswith("yours/"):
        raise PatinaError("The presets that came with the app stay; only yours can be deleted.", code=400)
    shutil.rmtree(_recipe_path(identity).parent)


def _draft(identity: str | None, text: str | None) -> tuple[Path, str, str]:
    """(the file to run, a stem for what it makes, a hash of everything it reads)"""
    if text is None:
        if not identity:
            raise PatinaError("Say which recipe, or give its text.", code=400)
        path = _recipe_path(identity)
        _checked_text(path.read_text(encoding="utf-8"))
        stem = path.stem if identity.startswith(("patina/", "form/")) else path.parent.name if identity.startswith("yours/") else "material"
        used = [path, *_measured(identity)]
    else:
        text = _checked_text(text)
        beside = _measured(identity)
        digest = hashlib.sha256(text.encode())
        for item in beside:
            digest.update(item.read_bytes())
        folder = root() / "drafts" / digest.hexdigest()[:24]
        folder.mkdir(parents=True, exist_ok=True)
        path = folder / "recipe.pat"
        path.write_text(text, encoding="utf-8")
        for item in beside:
            shutil.copyfile(item, folder / item.name)
        stem = identity.partition("/")[2] if identity and not identity.startswith("draft/") else "material"
        used = [path, *(folder / item.name for item in beside)]
        _trim(root() / "drafts")
    digest = hashlib.sha256(TAG.encode())
    for item in used:
        digest.update(item.read_bytes())
    return path, re.sub(r"[^a-z0-9]+", "_", stem.lower()).strip("_") or "material", digest.hexdigest()


def _drafted(path: Path) -> str | None:
    return f"draft/{path.parent.name}" if path.parent.parent == root() / "drafts" else None


def _trim(folder: Path) -> None:
    try:
        entries = sorted((p for p in folder.iterdir() if p.is_dir()), key=lambda p: p.stat().st_mtime, reverse=True)
    except OSError:
        return
    for old in entries[KEEP:]:
        shutil.rmtree(old, ignore_errors=True)


def _said(diagnostics: list) -> list[dict]:
    out = []
    for d in diagnostics or []:
        if isinstance(d, dict):
            span = d.get("span")
            line = span[0] if isinstance(span, (list, tuple)) and span and isinstance(span[0], int) else None
            out.append({"code": d.get("code"), "severity": d.get("severity") or "error", "message": str(d.get("message") or ""), "hint": d.get("hint"), "line": line})
    return out


def _failed(answer: dict) -> PatinaError:
    said = _said(answer.get("diagnostics") or [])
    first = next((d for d in said if d["severity"] == "error"), None)
    if first is None:
        return PatinaError("FormMaterials could not draw this recipe.")
    if first["code"] == "E503":
        return PatinaError("FormMaterials found no graphics card it can draw on. It needs a Vulkan driver on Windows and Linux.", said)
    where = f"Line {first['line']}: " if first["line"] else ""
    return PatinaError(f"{where}{first['message']}", said, 422)


def _rendered(code: int, out: str, err: str) -> dict:
    line = next((x for x in reversed(out.splitlines()) if x.startswith("FORM-PATINA ")), "")
    if not line:
        raise PatinaError(f"FormMaterials could not draw ({_tail(err)}).")
    answer = _json(line)
    if not answer.get("ok"):
        raise _failed(answer)
    return answer


def check(identity: str | None = None, text: str | None = None) -> dict:
    path, _, _ = _draft(identity, text)
    _, out, _ = _run(["check", str(path), "--json"], 120)
    answer = _json(out)
    return {"ok": bool(answer.get("ok")), "diagnostics": _said(answer.get("diagnostics") or [])}


def made_dir() -> Path:
    return root() / "made"


def made_file(key: str, name: str) -> Path:
    if not KEY.match(key) or not FILE.match(name):
        raise PatinaError("No such file.", code=404)
    path = made_dir() / key / name
    if not path.is_file():
        raise PatinaError("No such file.", code=404)
    return path


def _record(folder: Path) -> dict | None:
    try:
        record = json.loads((folder / "record.json").read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None
    os.utime(folder)
    return record


def _fresh(key: str) -> Path:
    folder = made_dir() / key
    shutil.rmtree(folder, ignore_errors=True)
    folder.mkdir(parents=True)
    return folder


def _finish(folder: Path, record: dict) -> dict:
    (folder / "record.json").write_text(json.dumps(record, indent=2) + "\n", encoding="utf-8")
    _trim(made_dir())
    return record


def preview(identity: str | None = None, text: str | None = None, sheet: bool = False) -> dict:
    path, stem, digest = _draft(identity, text)
    key = hashlib.sha256(f"{digest} preview {sheet}".encode()).hexdigest()[:24]
    kept = _record(made_dir() / key)
    own = path.with_name("picture.png") if text is None and str(identity).startswith("yours/") and not sheet else None
    if kept:
        if own and not own.is_file():
            shutil.copyfile(kept["path"], own)
        return {**kept, "id": _drafted(path) or identity, "cached": True}
    folder = _fresh(key)
    name = f"{stem}.png"
    look = [] if sheet else ["--panels", "sphere,rake_ul"]
    began = time.monotonic()
    code, out, err = _run(["sheet", str(path), "--size", "512", *look, "--json", "-o", str(folder / name)])
    if code or not (folder / name).is_file():
        shutil.rmtree(folder, ignore_errors=True)
        raise _failed(_json(out)) if "{" in out else PatinaError(f"FormMaterials could not draw ({_tail(err)}).")
    answer = _json(out)
    if own:
        shutil.copyfile(folder / name, own)
    warnings = _said([w for w in answer.get("warnings") or answer.get("diagnostics") or [] if isinstance(w, dict)])
    return _finish(folder, {"key": key, "id": _drafted(path) or identity, "file": name, "path": str(folder / name), "warnings": warnings, "seconds": round(time.monotonic() - began, 1), "cached": False})


def render(identity: str | None = None, text: str | None = None, size: int = 2048) -> dict:
    if size not in SIZES:
        raise PatinaError(f"The size is one of {', '.join(map(str, SIZES))}.", code=400)
    path, stem, digest = _draft(identity, text)
    key = hashlib.sha256(f"{digest} maps {size}".encode()).hexdigest()[:24]
    entry = next((r for r in recipes() if r["id"] == identity), None) if identity else None
    title = entry["name"] if entry else _title(stem)
    kept = _record(made_dir() / key)
    if kept:
        return {**kept, "id": _drafted(path) or identity, "title": title, "recipe": identity, "cached": True}
    folder = _fresh(key)
    began = time.monotonic()
    try:
        answer = _rendered(*_run(["form-render", str(path), str(folder), str(size), stem]))
        maps = {f["channel"]: Path(f["path"]).name for f in answer.get("files") or [] if f.get("kind") == "png" and f.get("channel") in CHANNELS}
        if "albedo" not in maps:
            raise PatinaError("FormMaterials wrote no colour map.")
    except PatinaError:
        shutil.rmtree(folder, ignore_errors=True)
        raise
    (folder / "export.json").unlink(missing_ok=True)
    tile = answer.get("tile_size")
    across = float(tile[0] if isinstance(tile, (list, tuple)) else tile or 1.0)
    facts = {"made_with": f"FormMaterials (Patina {VERSION} by Kim2091)", "recipe": identity, "name": title, "pixels": size, "relief_m": round(float(answer.get("depth") or 0.0) * across, 6)}
    if tile:
        facts["size_m"] = tile
    (folder / f"{stem}.json").write_text(json.dumps(facts, indent=2) + "\n", encoding="utf-8")
    return _finish(folder, {
        "key": key, "id": _drafted(path) or identity, "stem": stem, "title": title, "recipe": identity, "pixels": size, "size_m": tile, "relief_m": facts["relief_m"],
        "folder": str(folder), "maps": maps, "warnings": _said(answer.get("diagnostics") or []), "adapter": answer.get("adapter"),
        "seconds": round(time.monotonic() - began, 1), "cached": False,
    })


def kinds() -> list[dict]:
    out = []
    if ready() is None:
        return out
    for path in sorted((source() / "patina" / "start").glob("*.pat")):
        if path.name.endswith(".measured.pat"):
            continue
        about = next((line[6:].strip() for line in path.read_text(encoding="utf-8").splitlines()[:20] if line.startswith("# for:")), "")
        out.append({"id": path.stem, "name": _title(path.stem), "about": about})
    return out


def remake(kind: str, name: str, data: bytes) -> dict:
    if kind not in {k["id"] for k in kinds()}:
        raise PatinaError(f"FormMaterials has no starting material {str(kind)[:60]!r}.", code=400)
    suffix = next((s for s, magic in PICTURES.items() if data.startswith(magic)), None)
    if suffix is None or len(data) > PICTURE_LIMIT:
        raise PatinaError("Choose a PNG or JPEG picture of at most 64 MB.", code=400)
    slug = slug_of(name)
    if not slug:
        raise PatinaError("Give the recipe a name with letters or digits.", code=400)
    folder = yours_dir() / slug
    if folder.exists():
        raise PatinaError(f"You already have a recipe named {name.strip()[:80]}.")
    work = root() / "drafts" / f"remake-{slug}"
    shutil.rmtree(work, ignore_errors=True)
    work.mkdir(parents=True)
    try:
        original = work / f"original{suffix}"
        original.write_bytes(data)
        code, out, err = _run(["start", kind, str(original), "-o", str(work), "--size", "1024", "--force"])
        if code or not (work / "recipe.pat").is_file():
            raise PatinaError(f"FormMaterials could not measure that picture ({_tail(out or err)}).")
        folder.mkdir(parents=True)
        for path in [work / "recipe.pat", original, *work.glob("*.measured.pat")]:
            shutil.copyfile(path, folder / path.name)
        (folder / "about.json").write_text(json.dumps({"name": name.strip()[:80], "kind": kind}, ensure_ascii=False) + "\n", encoding="utf-8")
    finally:
        shutil.rmtree(work, ignore_errors=True)
    return read_recipe(f"yours/{slug}")


def compare(identity: str) -> dict:
    path = _recipe_path(identity)
    original = next((path.with_name(f"original{s}") for s in PICTURES if path.with_name(f"original{s}").is_file()), None)
    if original is None:
        raise PatinaError("That recipe was not made from a picture, so there is nothing to compare it with.", code=400)
    _, _, digest = _draft(identity, None)
    key = hashlib.sha256(f"{digest} compare".encode()).hexdigest()[:24]
    kept = _record(made_dir() / key)
    if kept:
        return {**kept, "cached": True}
    folder = _fresh(key)
    code, out, err = _run(["compare", str(path), str(original), "--size", "1024", "-o", str(folder / "compare.png")])
    if code or not (folder / "compare.png").is_file():
        shutil.rmtree(folder, ignore_errors=True)
        raise PatinaError(f"FormMaterials could not compare them ({_tail(out or err)}).")
    for extra in folder.iterdir():
        if extra.name != "compare.png":
            shutil.rmtree(extra, ignore_errors=True) if extra.is_dir() else extra.unlink()
    said = "\n".join(line for line in out.splitlines() if not line.startswith(("wrote ", "LOOK at")))
    return _finish(folder, {"key": key, "file": "compare.png", "path": str(folder / "compare.png"), "text": said[-6000:], "cached": False})


SHAPE_WORDS = {
    "fuel_pump": "A petrol pump of the 1950s, 1.75 m tall, in red and cream, with its hose and nozzle.",
    "ray_gun": "A toy ray gun, 28 cm long, with a smooth body along a bent line and a grooved grip.",
    "toaster": "A streamlined toaster, 33 cm wide, with a pale enamel body and pressed lines.",
    "van": "A small delivery van of the 1950s, 4.2 m long, in two colours. The first build takes a few minutes.",
}


def shapes() -> list[dict]:
    if ready() is None:
        return []
    out = []
    for path in sorted((source() / "examples" / "shapes").glob("*.py")):
        out.append({"id": path.stem, "name": _title(path.stem), "about": SHAPE_WORDS.get(path.stem, "")})
    return out


def build_shape(identity: str, wear: float = 0.0) -> dict:
    if identity not in {s["id"] for s in shapes()}:
        raise PatinaError(f"FormMaterials has no shape {str(identity)[:60]!r}. Only the ones that come with it can be built here.", code=404)
    if not 0.0 <= wear <= 1.0:
        raise PatinaError("Wear is from 0 (new) to 1 (a wreck).", code=400)
    wear = round(wear, 2)
    key = hashlib.sha256(f"{TAG} shape {identity} {wear}".encode()).hexdigest()[:24]
    kept = _record(made_dir() / key)
    if kept:
        return {**kept, "cached": True}
    path = source() / "examples" / "shapes" / f"{identity}.py"
    folder = _fresh(key)
    began = time.monotonic()
    try:
        if wear:
            text = path.read_text(encoding="utf-8")
            worn = folder / f"{identity}.py"
            worn.write_text(f"{text}\n\n_new = build\n\n\ndef build():\n    m = _new()\n    m.wear({wear})\n    return m\n", encoding="utf-8")
            path = worn
        code, out, err = _run(["export", str(path), "-o", str(folder / "out"), "--format", "glb", "--profile", "remix:metres", "--size", "2048"], SHAPE_SECONDS)
        found = sorted((folder / "out").glob("*.glb")) if (folder / "out").is_dir() else []
        if code or not found:
            raise PatinaError(f"FormMaterials could not build that shape ({_tail(out or err)}).")
        try:
            facts = json.loads((folder / "out" / "export.json").read_text(encoding="utf-8")).get("model") or {}
        except (OSError, ValueError):
            facts = {}
        os.replace(found[0], folder / f"{identity}.glb")
        shutil.rmtree(folder / "out", ignore_errors=True)
        (folder / f"{identity}.py").unlink(missing_ok=True)
    except PatinaError:
        shutil.rmtree(folder, ignore_errors=True)
        raise
    return _finish(folder, {
        "key": key, "file": f"{identity}.glb", "path": str(folder / f"{identity}.glb"), "title": _title(identity), "wear": wear,
        "triangles": facts.get("triangles"), "size_m": facts.get("size_m"), "seconds": round(time.monotonic() - began, 1), "cached": False,
    })


def told(topic: str, name: str | None = None) -> str:
    """What FormMaterials itself says, as text for an agent: status, recipes, recipe, guide, nodes, node, kinds or shapes."""
    if topic == "status":
        now = status()
        return json.dumps({k: now[k] for k in ("version", "installed", "supported", "reason", "adapter", "download_mb", "job", "busy")}, indent=1)
    if topic == "recipes":
        words = str(name or "").lower().split()
        found = [r for r in recipes() if all(w in f"{r['id']} {r['name']} {r['about']} {r.get('shelf', 'yours')}".lower() for w in words)]
        if len(found) <= 60:
            return "\n".join(f"{r['id']}  {r['name']}. {r['about']}" for r in found) or (
                f"Nothing has all of these words: {' '.join(words)}." if words else "No recipes: FormMaterials is not on this computer yet.")
        if len(found) <= 400:
            return f"{len(found)} materials. Add a word to read what each one is.\n" + ", ".join(r["id"] for r in found)
        shelves: dict[str, int] = {}
        for r in found:
            shelves[r.get("shelf", "Yours")] = shelves.get(r.get("shelf", "Yours"), 0) + 1
        return f"{len(found)} materials. Give name a shelf, or words such as oak floor.\n" + "\n".join(f"{k}: {n}" for k, n in shelves.items())
    if topic == "recipe":
        return read_recipe(str(name or ""))["text"]
    if topic == "kinds":
        return "\n".join(f"{k['id']}  {k['about']}" for k in kinds())
    if topic == "shapes":
        return "\n".join(f"{s['id']}  {s['about']}" for s in shapes())
    if topic == "guide":
        page = "guide.md" if not name else f"guide_{name}.md" if name in TOPICS else ""
        if not page:
            raise PatinaError(f"The guide's longer pages are {', '.join(TOPICS)}.", code=400)
        if ready() is None:
            raise PatinaError("FormMaterials is not on this computer yet. Open FormMaterials in the window and press Download.")
        return (source() / "patina" / page).read_text(encoding="utf-8")
    if topic in ("nodes", "node"):
        if topic == "node" and not re.fullmatch(r"[a-z0-9_]{1,40}", str(name or "")):
            raise PatinaError("Say which node, for example bricks.", code=400)
        code, out, err = _run(["nodes"] if topic == "nodes" else ["describe", str(name)], 120)
        if code:
            raise PatinaError(_tail(out or err), code=404)
        return out
    raise PatinaError("The topic is status, recipes, recipe, kinds, shapes, guide, nodes or node.", code=400)


INFO_TEXT = (
    "Read what FormMaterials knows. topic status: whether it is on this computer; recipes: the shelves and how many materials each has, or with words in name (oak floor, a shelf) the materials that have them; recipe: one recipe's text (name is its id); "
    "guide: how to write a recipe, on one page (name layers, materials or checks for the longer pages); nodes: every tool a recipe can use; node: one of them in full; "
    "shapes: the models it can build; kinds: the starting materials the person can measure a picture with."
)
PREVIEW_TEXT = (
    "Draw a FormMaterials material and answer the picture: a lit ball and the surface in low light, or with sheet true every map. Give id (from the recipes topic) or text, a recipe you wrote or changed. "
    "A mistake in the text comes back with its line and a hint. Nothing in the document changes. Look at the picture before you use a material."
)
RECIPE_PROPS = {
    "id": {"type": "string", "maxLength": 120, "description": "Recipe id, such as form/oak_plank_oiled, patina/red_brick_wall, yours/my-wall, or the draft/... a preview of your text answered"},
    "text": {"type": "string", "maxLength": TEXT_LIMIT, "description": "The recipe itself, in place of the text of id"},
}
SIZE_PROP = {"type": "integer", "enum": list(SIZES), "default": 2048, "description": "Width and height of the maps in pixels"}
NAME_PROP = {"type": "string", "maxLength": 80, "description": "With text or a draft: also keep it under this name among the person's own recipes"}


def make(identity: str | None, text: str | None, name: str | None, size: int) -> dict:
    """The maps for an agent's call; a text with a name is kept as one of the person's recipes first."""
    if name and (text is not None or str(identity).startswith("draft/")):
        given = text if text is not None else _recipe_path(str(identity)).read_text(encoding="utf-8")
        identity, text = save_recipe(name, given, identity)["id"], None
    return render(identity, text, size)
