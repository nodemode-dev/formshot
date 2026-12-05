import asyncio
import json
import re
import secrets
import shutil
import stat
import time
import zipfile
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from starlette.concurrency import run_in_threadpool

from app import window_key
from app.agent import consent, events
from app.engine import EngineError, EngineUnavailable, engine
from app.plugins import host, manifest, materials
from app.plugins.host import registry
from app.routers import imports

router = APIRouter(prefix="/api/plugins", tags=["plugins"])
ZIP_LIMIT = 64 * 1024 * 1024
UNPACKED_LIMIT = 256 * 1024 * 1024
ENTRY_LIMIT = 4000
OFFERS = ["deny", "once"]
BLOCKED = "Outside agents and scripts are blocked in FormShot's settings, so plugins with code cannot run. Allow agents there first."
DECLINED = "The person declined to run this plugin's code."
NO_ANSWER = "Nobody answered the permission prompt in the FormShot window."
CHANGED = "The plugin's code changed while the permission prompt was open; enable it again."
NOT_ZIP = "Send the plugin as multipart/form-data with one .zip file part"
_pending: dict[str, str] = {}
_tasks: set[asyncio.Task] = set()


def _body_error(error: manifest.Invalid) -> HTTPException:
    return HTTPException(400, f"{manifest.FILE}: {error}")


async def _json(request: Request) -> dict:
    try:
        body = await request.json()
    except ValueError:
        raise HTTPException(400, "Send a JSON object") from None
    if not isinstance(body, dict):
        raise HTTPException(400, "Send a JSON object")
    return body


def _known(pid: str) -> dict:
    info = registry.one(pid)
    if info is None:
        raise HTTPException(404, f"No plugin {pid!r} is installed or offered as an example")
    return info


def _user(pid: str) -> Path:
    folder = registry.user_folder(pid)
    if folder is None:
        if registry.example_folder(pid) is not None:
            raise HTTPException(409, f"{pid} is an example that is not installed; enable or install it first")
        raise HTTPException(404, f"No plugin {pid!r} is installed")
    return folder


def _copy(src: Path, dst: Path) -> None:
    dst.mkdir(mode=0o700, parents=True)
    for item in sorted(src.iterdir()):
        if item.is_symlink() or item.name == "__pycache__" or item.name.startswith("."):
            continue
        if item.is_dir():
            _copy(item, dst / item.name)
        elif item.is_file():
            shutil.copyfile(item, dst / item.name)


def _place(staged: Path, pid: str) -> Path:
    target = host.plugins_dir() / pid
    if target.is_symlink():
        raise HTTPException(400, f"{target} is a link; remove it by hand first")
    if target.exists():
        registry.stop(pid)
        old = target.with_name(f".old-{pid}-{secrets.token_hex(4)}")
        target.rename(old)
        shutil.rmtree(old, ignore_errors=True)
    staged.rename(target)
    entry = registry.entry(pid)
    if entry.get("enabled") and "granted" in entry and entry["granted"] != host.code_hash(target):
        entry["enabled"] = False
        registry.get(pid).set_state("stopped", "The plugin was replaced with different code; enable it again")
    registry.write()
    if entry.get("enabled"):
        _activate(pid, target)
    return target


def _stage() -> Path:
    folder = host.plugins_dir() / f".staging-{secrets.token_hex(8)}"
    folder.mkdir(mode=0o700)
    return folder


def _unzip(archive: Path, into: Path) -> Path:
    try:
        bundle = zipfile.ZipFile(archive)
    except zipfile.BadZipFile:
        raise HTTPException(400, "The upload is not a ZIP archive") from None
    with bundle:
        infos = bundle.infolist()
        if len(infos) > ENTRY_LIMIT:
            raise HTTPException(400, f"The archive holds more than {ENTRY_LIMIT} entries")
        if sum(i.file_size for i in infos) > UNPACKED_LIMIT:
            raise HTTPException(400, "The archive unpacks to more than 256 MB")
        for info in infos:
            name = info.filename
            parts = [p for p in name.split("/") if p not in ("", ".")]
            if not parts or parts[0] == "__MACOSX" or parts[-1] == ".DS_Store":
                continue
            if "\\" in name or name.startswith("/") or re.match(r"^[A-Za-z]:", name) or ".." in parts:
                raise HTTPException(400, f"The archive entry {name!r} leaves its folder")
            if stat.S_ISLNK(info.external_attr >> 16):
                raise HTTPException(400, f"The archive entry {name!r} is a link; plugins hold plain files only")
            target = into.joinpath(*parts)
            if info.is_dir():
                target.mkdir(mode=0o700, parents=True, exist_ok=True)
                continue
            target.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
            with bundle.open(info) as source, open(target, "wb") as out:
                shutil.copyfileobj(source, out)
    if (into / manifest.FILE).is_file():
        return into
    tops = [p for p in into.iterdir() if p.name != "__MACOSX"]
    if len(tops) == 1 and tops[0].is_dir() and (tops[0] / manifest.FILE).is_file():
        return tops[0]
    raise HTTPException(400, f"The archive has no {manifest.FILE} at its top or in its one top folder")


def _install_staged(root: Path) -> dict:
    try:
        raw = json.loads((root / manifest.FILE).read_text(encoding="utf-8"))
        pid = raw.get("id") if isinstance(raw, dict) else None
        manifest.check(raw, root, pid if isinstance(pid, str) else None)
    except (OSError, UnicodeDecodeError, ValueError) as error:
        if isinstance(error, manifest.Invalid):
            raise _body_error(error) from None
        raise HTTPException(400, f"{manifest.FILE} is not readable JSON: {error}") from None
    registry.entry(pid)["origin"] = "user"
    _place(root, pid)
    return registry.one(pid)


class ZipUpload(imports.Upload):
    def begin(self, field: str, filename: str | None) -> None:
        if filename is None:
            super().begin(field, filename)
            return
        if self.files:
            raise HTTPException(400, "Send one plugin ZIP per install")
        if not filename.lower().endswith(".zip"):
            raise HTTPException(400, NOT_ZIP)
        self.handle = (self.folder / "plugin.zip").open("wb")
        self.size = 0
        self.files.append("plugin.zip")

    def write(self, data: bytes) -> None:
        if self.handle is not None and self.size + len(data) > ZIP_LIMIT:
            raise HTTPException(413, "A plugin ZIP may be at most 64 MB")
        super().write(data)


def _install_example(pid: str) -> dict:
    source = registry.example_folder(pid)
    if source is None:
        raise HTTPException(404, f"No example plugin {pid!r}")
    staging = _stage()
    try:
        _copy(source, staging / pid)
        _install_staged(staging / pid)
        registry.entry(pid)["origin"] = "example"
        registry.write()
        return registry.one(pid)
    finally:
        shutil.rmtree(staging, ignore_errors=True)


def _install_template(pid: str) -> dict:
    if not isinstance(pid, str) or not manifest.ID.match(pid) or len(pid) > manifest.ID_LIMIT:
        raise HTTPException(400, "A new plugin id is lower case letters and digits joined by single dashes, at most 48 characters")
    if registry.user_folder(pid) is not None or (host.plugins_dir() / pid).exists():
        raise HTTPException(409, f"A plugin {pid!r} is already installed")
    root = host.examples_dir()
    if root is None or not (root / "template" / manifest.FILE).is_file():
        raise HTTPException(404, "The plugin template is not shipped with this FormShot")
    staging = _stage()
    try:
        _copy(root / "template", staging / pid)
        path = staging / pid / manifest.FILE
        raw = json.loads(path.read_text(encoding="utf-8"))
        raw["id"] = pid
        raw["name"] = " ".join(w.capitalize() for w in pid.split("-"))
        path.write_text(json.dumps(raw, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        return _install_staged(staging / pid)
    finally:
        shutil.rmtree(staging, ignore_errors=True)


def _materials_on(pid: str, folder: Path) -> None:
    plugin = registry.get(pid)
    rel = plugin.manifest.get("materials")
    entry = registry.entry(pid)
    previous = entry.get("presets") if isinstance(entry.get("presets"), dict) else {}
    if not rel:
        materials.remove(previous)
        entry.pop("presets", None)
        return
    written, warnings = materials.install(pid, folder, rel, previous)
    materials.remove({k: v for k, v in previous.items() if k not in written})
    checked = 0
    for key, info in list(written.items()):
        try:
            engine.dispatch("library.get", {"id": info["id"]})
            checked += 1
        except EngineUnavailable:
            break
        except EngineError as error:
            materials.remove({key: info})
            written.pop(key)
            warnings.append(f"{info['id']}: the library refused it ({error})")
    entry["presets"] = written
    for text in warnings:
        plugin.log("warning", text)
    plugin.log("info", f"{len(written)} material presets added to the library as user presets ({checked} checked by the engine)")


def _materials_off(pid: str) -> None:
    entry = registry.entry(pid)
    record = entry.pop("presets", None)
    if isinstance(record, dict) and record:
        count = materials.remove(record)
        registry.get(pid).log("info", f"{count} material presets removed from the library")


def _activate(pid: str, folder: Path) -> None:
    plugin = registry.get(pid)
    try:
        plugin.manifest = manifest.load(folder, pid)
    except manifest.Invalid as error:
        plugin.set_state("refused", f"{manifest.FILE}: {error}")
        raise _body_error(error) from None
    _materials_on(pid, folder)
    registry.entry(pid)["enabled"] = True
    registry.write()
    if "main" in plugin.manifest:
        registry.start(pid)
    else:
        plugin.set_state("running")


def _deactivate(pid: str, state: str = "stopped", reason: str = "") -> None:
    registry.entry(pid)["enabled"] = False
    registry.stop(pid, state, reason)
    _materials_off(pid)
    registry.write()


def _withdraw(pid: str) -> None:
    rid = _pending.pop(pid, None)
    request = consent._waiting.pop(rid, None) if rid else None
    if request is not None:
        request["event"].set()
        events.publish("consent.withdrawn", id=rid)


async def _ask(pid: str, folder: Path) -> str:
    if pid in _pending and _pending[pid] in consent._waiting:
        return _pending[pid]
    plugin = registry.get(pid)
    m = plugin.manifest
    rid = secrets.token_urlsafe(12)
    request = {"id": rid, "agent": f"Plugin {m.get('name', pid)}"[:80],
               "what": f"run the code of the plugin {m.get('name', pid)} {m.get('version', '')} ({pid}) as its own program, with the powers of a script"[:300],
               "offers": OFFERS, "always": "none", "expires": int((time.time() + consent.ASK_SECONDS) * 1000), "escape": "deny",
               "kind": "plugin", "event": asyncio.Event(), "answer": None}
    asked = await run_in_threadpool(host.code_hash, folder)
    consent._waiting[rid] = request
    _pending[pid] = rid
    plugin.set_state("needs_permission", "Waiting for the person to allow the plugin's code in the window")
    events.publish("consent.asked", request=consent.public(request))
    task = asyncio.get_running_loop().create_task(_await(pid, folder, rid, request, asked))
    _tasks.add(task)
    task.add_done_callback(_tasks.discard)
    return rid


async def _await(pid: str, folder: Path, rid: str, request: dict, asked: str) -> None:
    plugin = registry.get(pid)
    try:
        await asyncio.wait_for(request["event"].wait(), consent.ASK_SECONDS)
    except asyncio.TimeoutError:
        pass
    finally:
        if consent._waiting.pop(rid, None) is not None:
            events.publish("consent.withdrawn", id=rid)
        if _pending.get(pid) == rid:
            _pending.pop(pid, None)
    reply = request["answer"]
    if reply in ("once", "always"):
        if await run_in_threadpool(host.code_hash, folder) != asked:
            plugin.set_state("stopped", CHANGED)
            return
        registry.entry(pid)["granted"] = asked
        plugin.log("info", "The person allowed the plugin's code")
        await run_in_threadpool(_activate, pid, folder)
    elif reply == "deny":
        plugin.log("warning", DECLINED)
        plugin.set_state("refused", DECLINED)
    elif plugin.state == "needs_permission":
        plugin.set_state("stopped", NO_ANSWER)


@router.get("")
async def list_plugins(request: Request) -> dict:
    window_key.require(request)
    return await run_in_threadpool(registry.listing)


@router.post("/install")
async def install(request: Request) -> dict:
    window_key.require(request)
    kind = request.headers.get("content-type", "")
    if kind.lower().startswith("multipart/form-data"):
        found = re.search(r'boundary="?([^";]+)"?', kind)
        if not found:
            raise HTTPException(400, NOT_ZIP)
        declared = request.headers.get("content-length", "")
        if declared.isdigit() and int(declared) > ZIP_LIMIT + 1_000_000:
            raise HTTPException(413, "A plugin ZIP may be at most 64 MB")
        staging = await run_in_threadpool(_stage)
        upload = ZipUpload(staging)
        try:
            await imports.receive(request, upload, found.group(1).encode("latin-1"))
            upload.close()
            if not upload.files:
                raise HTTPException(400, NOT_ZIP)
            root = await run_in_threadpool(_unzip, staging / "plugin.zip", staging / "unpacked")
            return await run_in_threadpool(_install_staged, root)
        finally:
            upload.close()
            shutil.rmtree(staging, ignore_errors=True)
    body = await _json(request)
    if "template" in body:
        return await run_in_threadpool(_install_template, body.get("template"))
    if "example" in body:
        pid = body.get("example")
        if not isinstance(pid, str):
            raise HTTPException(400, "example is a plugin id")
        return await run_in_threadpool(_install_example, pid)
    raise HTTPException(400, "Send a plugin ZIP, or {\"template\": new id}, or {\"example\": id}")


@router.post("/{pid}/enable")
async def enable(pid: str, request: Request) -> dict:
    window_key.require(request)
    _known(pid)
    if registry.user_folder(pid) is None:
        await run_in_threadpool(_install_example, pid)
    folder = _user(pid)
    info = await run_in_threadpool(registry.describe, pid, folder, "user")
    if info["state"] == "refused" and not registry.get(pid).manifest:
        raise HTTPException(400, info.get("reason", "The plugin's manifest is not valid"))
    plugin = registry.get(pid)
    if info["has_code"]:
        if consent.blocked():
            plugin.set_state("refused", BLOCKED)
            raise HTTPException(403, BLOCKED)
        if registry.entry(pid).get("granted") != await run_in_threadpool(host.code_hash, folder):
            rid = await _ask(pid, folder)
            return {**await run_in_threadpool(registry.describe, pid, folder, "user"), "request": rid}
    if plugin.state in ("refused", "crashed"):
        plugin.set_state("stopped")
    await run_in_threadpool(_activate, pid, folder)
    return await run_in_threadpool(registry.describe, pid, folder, "user")


@router.post("/{pid}/disable")
async def disable(pid: str, request: Request) -> dict:
    window_key.require(request)
    folder = _user(pid)
    _withdraw(pid)
    await run_in_threadpool(_deactivate, pid)
    return await run_in_threadpool(registry.describe, pid, folder, "user")


@router.post("/{pid}/restart")
async def restart(pid: str, request: Request) -> dict:
    window_key.require(request)
    folder = _user(pid)
    entry = registry.entry(pid)
    if not entry.get("enabled"):
        raise HTTPException(409, "The plugin is not enabled; enable it first")
    plugin = registry.get(pid)
    await run_in_threadpool(registry.stop, pid)
    if "main" in plugin.manifest:
        if entry.get("granted") != await run_in_threadpool(host.code_hash, folder):
            await run_in_threadpool(_deactivate, pid, "stopped", "The plugin's code changed since it was allowed; enable it again")
            raise HTTPException(409, "The plugin's code changed since it was allowed; enable it again")
        await run_in_threadpool(registry.start, pid)
    else:
        await run_in_threadpool(_activate, pid, folder)
    return await run_in_threadpool(registry.describe, pid, folder, "user")


@router.get("/{pid}/log")
def plugin_log(pid: str, request: Request) -> dict:
    window_key.require(request)
    _known(pid)
    return {"id": pid, "lines": list(registry.get(pid).lines)}


def _running(pid: str):
    _user(pid)
    plugin = registry.get(pid)
    if plugin.state not in ("starting", "running") or plugin.process is None:
        raise HTTPException(409, f"The plugin {pid} is not running")
    return plugin


@router.post("/{pid}/command")
async def run_command(pid: str, request: Request) -> dict:
    window_key.require(request)
    body = await _json(request)
    plugin = _running(pid)
    command = body.get("command")
    if not any(c["id"] == command for c in plugin.manifest.get("commands", [])):
        raise HTTPException(404, f"The plugin {pid} has no command {command!r}")
    plugin.send({"type": "command", "id": command})
    return {"ok": True, "id": pid, "command": command}


def _value(field: dict, value):
    kind = field["kind"]
    if kind == "label":
        raise HTTPException(400, f"{field['id']} is a label and holds no value")
    if kind == "button":
        return None
    if kind == "number":
        if isinstance(value, bool) or not isinstance(value, (int, float)):
            raise HTTPException(400, f"{field['id']} takes a number")
        if "min" in field:
            value = max(field["min"], value)
        if "max" in field:
            value = min(field["max"], value)
        return value
    if kind == "toggle":
        if not isinstance(value, bool):
            raise HTTPException(400, f"{field['id']} takes true or false")
        return value
    if kind == "choice":
        if value not in field["options"]:
            raise HTTPException(400, f"{field['id']} takes one of {', '.join(field['options'])}")
        return value
    if not isinstance(value, str) or len(value) > 4096:
        raise HTTPException(400, f"{field['id']} takes a text of at most 4096 characters")
    if kind == "colour" and not re.match(r"^#[0-9a-fA-F]{6}\Z", value):
        raise HTTPException(400, f"{field['id']} takes a colour written #rrggbb")
    return value


def _panel(plugin, panel_id) -> dict:
    panel = next((p for p in plugin.manifest.get("panels", []) if p["id"] == panel_id), None)
    if panel is None:
        raise HTTPException(404, f"The plugin {plugin.id} has no panel {panel_id!r}")
    return panel


@router.post("/{pid}/panel")
async def panel_change(pid: str, request: Request) -> dict:
    window_key.require(request)
    body = await _json(request)
    folder = _user(pid)
    plugin = registry.get(pid)
    if not plugin.manifest:
        await run_in_threadpool(registry.describe, pid, folder, "user")
    panel = _panel(plugin, body.get("panel"))
    field = next((f for f in panel["fields"] if f["id"] == body.get("field")), None)
    if field is None:
        raise HTTPException(404, f"The panel {panel['id']} has no field {body.get('field')!r}")
    value = _value(field, body.get("value"))
    if field["kind"] != "button":
        plugin.panels.setdefault(panel["id"], {})[field["id"]] = value
        await run_in_threadpool(registry.remember_panels, plugin)
    values = plugin.values(panel["id"])
    delivered = plugin.state in ("starting", "running") and plugin.send(
        {"type": "panel", "panel": panel["id"], "field": field["id"], "value": value, "values": values})
    events.publish("plugin.panel", id=pid, panel=panel["id"], values=values)
    return {"ok": True, "id": pid, "panel": panel["id"], "values": values, "delivered": bool(delivered)}


@router.get("/{pid}/panel/{panel_id}")
async def panel_values(pid: str, panel_id: str, request: Request) -> dict:
    window_key.require(request)
    folder = _user(pid)
    plugin = registry.get(pid)
    if not plugin.manifest:
        await run_in_threadpool(registry.describe, pid, folder, "user")
    panel = _panel(plugin, panel_id)
    if "panel_opened" in plugin.manifest.get("events", []) and plugin.state in ("starting", "running"):
        plugin.send({"type": "event", "name": "panel_opened", "data": {"panel": panel["id"]}})
    return {"id": pid, "panel": panel["id"], "values": plugin.values(panel["id"])}


@router.delete("/{pid}")
async def remove(pid: str, request: Request) -> dict:
    window_key.require(request)
    folder = _user(pid)
    _withdraw(pid)
    await run_in_threadpool(_deactivate, pid)

    def drop() -> None:
        old = folder.with_name(f".old-{pid}-{secrets.token_hex(4)}")
        folder.rename(old)
        shutil.rmtree(old, ignore_errors=True)
        registry.state.pop(pid, None)
        registry.write()

    await run_in_threadpool(drop)
    registry.plugins.pop(pid, None)
    events.publish("plugin.state", id=pid, state="removed", reason="")
    return {"ok": True, "id": pid, "data": str(host.home() / ".formshot" / "plugin-data" / pid)}
