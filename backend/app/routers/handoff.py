"""Models and materials handed over by other Form apps (0.5.0).

The family hands work over through two places: the GoF folder (FORMSCULPT_GOF, else Formsculpt/GoF in the home folder),
where FormSculpt, FormFabric and FormBlocks write files and gof.json, and FormSurface's exports folder (FORMSURFACE_DATA, else the
data folder its service reports at /api/health, else FormSurface in the home folder). This router watches both while the
window is open, holds what arrives for FormShot, and asks the person in the window before anything is opened. Each app
can be asked about, always allowed or blocked; the choice is kept in handoff.json in the data folder."""

import json
import os
import secrets
import threading
import time
import urllib.error
import urllib.request
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from starlette.concurrency import run_in_threadpool

from app import formportal_paths, handoff_watch, window_key
from app.agent import config, events
from app.engine import EngineError, EngineUnavailable, engine

router = APIRouter(prefix="/api/handoff", tags=["handoff"])

APPS = {"formcad": "FormCAD", "formsculpt": "FormSculpt", "formsurface": "FormSurface", "formfabric": "FormFabric", "formblocks": "FormBlocks"}
CHOICES = ("ask", "allowed", "blocked")
GOF_MANIFEST = "gof.json"
GOF_TARGETS = ("formshot", "any")
SURFACE_PORT = 8766
HEALTH_SECONDS = 30.0
SCAN_SECONDS = 2.0
STABLE_SECONDS = 1.5
LIVE_SECONDS = 8.0
MAP_EXTENSIONS = ("png", "tif", "tiff", "exr", "hdr", "jpg", "jpeg", "psd")
MODES = ("new", "add")
ANSWERS = ("deny", "once", "always")
_lock = threading.RLock()
_opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
_health = {"at": -HEALTH_SECONDS, "data": None}
_offers: dict[str, dict] = {}
_watch: dict = {"thread": None, "window": -LIVE_SECONDS}


def _store_path() -> Path:
    return config.data_dir() / "handoff.json"


def stored() -> dict:
    try:
        found = json.loads(_store_path().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return found if isinstance(found, dict) else {}


def _save(values: dict) -> None:
    part = _store_path().with_name("handoff.json.part")
    part.write_text(json.dumps(values, indent=1), encoding="utf-8")
    part.replace(_store_path())


def app_choices() -> dict:
    kept = stored().get("apps")
    kept = kept if isinstance(kept, dict) else {}
    return {app: kept.get(app) if kept.get(app) in CHOICES else "ask" for app in APPS}


def set_choice(app: str, choice: str) -> dict:
    if app not in APPS:
        raise HTTPException(400, f"app is one of {', '.join(APPS)}")
    if choice not in CHOICES:
        raise HTTPException(400, f"choice is one of {', '.join(CHOICES)}")
    with _lock:
        values = stored()
        apps = values.get("apps") if isinstance(values.get("apps"), dict) else {}
        apps[app] = choice
        values["apps"] = apps
        _save(values)
    return app_choices()


def gof_folder() -> Path:
    given = config.env("HANDOFF_GOF") or os.environ.get("FORMSCULPT_GOF", "").strip()
    return Path(given).expanduser() if given else Path.home() / "Formsculpt" / "GoF"


def _surface_health() -> str | None:
    now = time.monotonic()
    if now - _health["at"] < HEALTH_SECONDS:
        return _health["data"]
    port = os.environ.get("FORMSURFACE_PORT", "").strip()
    base = os.environ.get("FORMSURFACE_SERVICE", "").strip() or f"http://127.0.0.1:{port if port.isdigit() else SURFACE_PORT}"
    data = None
    try:
        with _opener.open(base.rstrip("/") + "/api/health", timeout=1.0) as reply:
            found = json.loads(reply.read().decode("utf-8") or "{}")
        data = str(found.get("data") or "") or None if isinstance(found, dict) else None
    except (urllib.error.URLError, OSError, ValueError):
        data = None
    _health.update(at=now, data=data)
    return data


def surface_exports() -> Path:
    given = config.env("HANDOFF_SURFACE") or os.environ.get("FORMSURFACE_DATA", "").strip()
    if given:
        return Path(given).expanduser() / "exports"
    reported = _surface_health()
    if reported:
        return Path(reported).expanduser() / "exports"
    return Path.home() / "FormSurface" / "exports"


def sources() -> list[dict]:
    gof, surface = gof_folder(), surface_exports()
    return [
        {"id": "gof", "label": "GoF folder", "apps": ["formsculpt", "formfabric", "formblocks"], "folder": str(gof), "found": (gof / GOF_MANIFEST).is_file()},
        {"id": "formsurface", "label": "FormSurface exports", "apps": ["formsurface"], "folder": str(surface), "found": surface.is_dir()},
    ]


def _app_id(value) -> str | None:
    text = str(value or "").strip().lower()
    return text if text in APPS else None


def _mtime(path: Path) -> float:
    try:
        return path.stat().st_mtime
    except OSError:
        return 0.0


def gof_items() -> list[dict]:
    folder = gof_folder()
    try:
        manifest = json.loads((folder / GOF_MANIFEST).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return []
    if not isinstance(manifest, dict) or not isinstance(manifest.get("objects"), list):
        return []
    top = manifest.get("app")
    now = time.time()
    out = []
    for entry in manifest["objects"]:
        if not isinstance(entry, dict):
            continue
        file = str(entry.get("file") or "")
        fmt = str(entry.get("format") or Path(file).suffix.lstrip(".")).lower()
        path = folder / file
        if not file or Path(file).name != file or fmt == "package" or not path.is_file():
            continue
        changed = _mtime(path)
        target = str(entry.get("target") or "").lower()
        app = _app_id(entry.get("app")) or _app_id(top)
        out.append({
            "key": f"gof:{file}", "source": "gof", "path": str(folder), "item": file, "file": str(path),
            "app": app, "app_name": APPS.get(app or "", str(entry.get("app") or top or "")), "title": str(entry.get("name") or file),
            "format": fmt, "target": target, "for_formshot": target in GOF_TARGETS, "triangles": entry.get("triangles"),
            "units": entry.get("units"), "sent": entry.get("sent"), "changed": changed,
            "mark": f"{entry.get('sent')}:{entry.get('revision')}:{changed}", "stable": now - changed >= STABLE_SECONDS,
        })
    return out


def surface_items() -> list[dict]:
    exports = surface_exports()
    try:
        folders = [p for p in exports.iterdir() if p.is_dir() and not p.name.startswith(".")]
    except OSError:
        return []
    now = time.time()
    out = []
    for folder in folders:
        stem = folder.name
        try:
            files = [p for p in folder.iterdir() if p.is_file()]
        except OSError:
            continue
        maps = [p for p in files if p.name.startswith(f"{stem}_") and p.suffix.lower().lstrip(".") in MAP_EXTENSIONS]
        mesh = folder / f"{stem}.obj"
        if not maps and not mesh.is_file():
            continue
        changed = max(_mtime(p) for p in maps + ([mesh] if mesh.is_file() else []))
        out.append({
            "key": f"formsurface:{stem}", "source": "formsurface", "path": str(folder), "item": None, "file": str(folder),
            "app": "formsurface", "app_name": APPS["formsurface"], "title": stem, "format": "maps", "target": "any",
            "for_formshot": True, "maps": len(maps), "mesh": mesh.is_file(), "changed": changed,
            "mark": f"{len(maps)}:{changed}", "stable": now - changed >= STABLE_SECONDS,
        })
    return out


def available() -> list[dict]:
    return sorted(gof_items() + surface_items(), key=lambda i: i["changed"], reverse=True)


def model_of(item: dict) -> str | None:
    if item.get("source") == "formsurface":
        return str(Path(item["path"]) / f"{item['title']}.obj") if item.get("mesh") else None
    return item.get("file")


def run_engine(name: str, args: dict):
    try:
        return engine.dispatch(name, args)
    except EngineUnavailable as error:
        raise HTTPException(503, str(error)) from None
    except EngineError as error:
        raise HTTPException(error.status, str(error)) from None


def open_offer(offer: dict, mode: str, auto: bool = False) -> dict:
    args = {"path": offer["path"], "as": mode}
    if offer.get("item"):
        args["item"] = offer["item"]
    result = run_engine("handoff.open", args)
    events.publish("document.changed", source="handoff")
    events.publish("handoff.opened", id=offer.get("id"), app=offer.get("app"), app_name=offer.get("app_name"), title=offer.get("title"), mode=mode, auto=auto)
    return result


def _public(offer: dict) -> dict:
    return {k: v for k, v in offer.items() if k not in ("mark", "stable", "for_formshot")}


def pending() -> list[dict]:
    return sorted((_public(o) for o in _offers.values()), key=lambda o: o["arrived"])


def _arrive(item: dict) -> None:
    choice = app_choices().get(item.get("app") or "", "ask")
    if choice == "blocked":
        events.publish("handoff.blocked", app=item.get("app"), title=item.get("title"))
        return
    for old in [k for k, o in _offers.items() if o["key"] == item["key"]]:
        _offers.pop(old, None)
        events.publish("handoff.withdrawn", id=old)
    offer = {**item, "id": secrets.token_urlsafe(9), "arrived": int(time.time() * 1000)}
    if choice == "allowed":
        try:
            open_offer(offer, "add", auto=True)
        except HTTPException as error:
            offer["error"] = str(error.detail)
        else:
            return
    _offers[offer["id"]] = offer
    events.publish("handoff.offered", offer=_public(offer))


def scan() -> int:
    fresh = []
    with _lock:
        values = stored()
        seen = values.get("seen") if isinstance(values.get("seen"), dict) else {}
        started = values.get("started") if isinstance(values.get("started"), dict) else {}
        for source, folder, items in (("gof", gof_folder(), gof_items()), ("formsurface", surface_exports(), surface_items())):
            place = f"{source}:{folder}"
            first = place not in started
            for item in items:
                if not item["for_formshot"] or not item["stable"]:
                    continue
                key = f"{place}|{item['key']}"
                if seen.get(key) == item["mark"]:
                    continue
                seen[key] = item["mark"]
                if not first and not handoff_watch.linked(model_of(item)):
                    fresh.append(item)
            if folder.is_dir():
                started[place] = int(time.time())
        values["seen"], values["started"] = seen, started
        _save(values)
    for item in fresh:
        _arrive(item)
    return len(fresh)


def _window_live() -> bool:
    return time.monotonic() - _watch["window"] <= LIVE_SECONDS or events.watching() > 0


def _loop() -> None:
    while True:
        time.sleep(SCAN_SECONDS)
        if not _window_live():
            continue
        try:
            scan()
        except Exception:
            continue


def ensure_watcher() -> None:
    _watch["window"] = time.monotonic()
    with _lock:
        if _watch["thread"] is None:
            _watch["thread"] = threading.Thread(target=_loop, name="formshot-handoff-watch", daemon=True)
            _watch["thread"].start()
    handoff_watch.ensure()


@router.get("/apps")
def get_apps(request: Request) -> dict:
    window_key.require(request)
    return {"apps": app_choices(), "names": APPS, "choices": list(CHOICES)}


async def _body(request: Request) -> dict:
    try:
        body = await request.json()
    except ValueError:
        body = {}
    return body if isinstance(body, dict) else {}


@router.post("/apps")
async def post_apps(request: Request) -> dict:
    body = await _body(request)
    return {"apps": set_choice(str(body.get("app") or ""), str(body.get("choice") or "")), "names": APPS}


@router.get("/offers")
async def get_offers(request: Request) -> dict:
    window_key.require(request)
    ensure_watcher()
    await run_in_threadpool(scan)
    return {"offers": pending(), "apps": app_choices(), "names": APPS, "sources": await run_in_threadpool(sources),
            "portal": await run_in_threadpool(portal_installs)}


def portal_installs() -> dict:
    return {app: formportal_paths.installed(app) is not None for app in APPS}


def answer(oid: str, reply: str, mode: str) -> dict:
    if reply not in ANSWERS:
        raise HTTPException(400, f"answer is one of {', '.join(ANSWERS)}")
    if mode not in MODES:
        raise HTTPException(400, f"as is one of {', '.join(MODES)}")
    with _lock:
        offer = _offers.pop(oid, None)
    if offer is None:
        raise HTTPException(404, "That hand-off is no longer waiting")
    events.publish("handoff.withdrawn", id=oid)
    if reply == "deny":
        return {"ok": True, "id": oid, "answer": reply}
    if reply == "always" and offer.get("app"):
        set_choice(offer["app"], "allowed")
    try:
        result = open_offer(offer, mode)
    except HTTPException:
        with _lock:
            _offers[oid] = offer
        events.publish("handoff.offered", offer=_public(offer))
        raise
    if reply == "always" and offer.get("app"):
        _open_held(offer["app"])
    return {"ok": True, "id": oid, "answer": reply, "as": mode, "result": result, "apps": app_choices()}


def _open_held(app: str) -> None:
    with _lock:
        held = sorted((o for o in _offers.values() if o.get("app") == app), key=lambda o: o["arrived"])
        for o in held:
            _offers.pop(o["id"], None)
    for o in held:
        events.publish("handoff.withdrawn", id=o["id"])
        try:
            open_offer(o, "add", auto=True)
        except HTTPException as error:
            o["error"] = str(error.detail)
            with _lock:
                _offers[o["id"]] = o
            events.publish("handoff.offered", offer=_public(o))


@router.post("/offers/{oid}")
async def post_answer(oid: str, request: Request) -> dict:
    body = await _body(request)
    return await run_in_threadpool(answer, oid, str(body.get("answer") or ""), str(body.get("as") or "add"))


@router.get("/available")
async def get_available(request: Request) -> dict:
    window_key.require(request)
    items = await run_in_threadpool(available)
    for item in items:
        item["model"] = model_of(item)
        item["sync"] = handoff_watch.find(item["model"])
    return {"items": items, "sources": await run_in_threadpool(sources), "links": handoff_watch.links()}


def _target(body: dict) -> dict:
    path = str(body.get("path") or "").strip()
    if not path:
        raise HTTPException(400, "Give path: the file or folder another Form app wrote")
    args = {"path": path}
    item = body.get("item")
    if isinstance(item, (str, int)) and str(item).strip():
        args["item"] = item
    return args


@router.post("/inspect")
async def post_inspect(request: Request) -> dict:
    args = _target(await _body(request))
    return await run_in_threadpool(run_engine, "handoff.inspect", args)


@router.post("/open")
async def post_open(request: Request) -> dict:
    body = await _body(request)
    mode = str(body.get("as") or "add")
    if mode not in MODES:
        raise HTTPException(400, f"as is one of {', '.join(MODES)}")
    args = _target(body)
    result = await run_in_threadpool(open_offer, {**args, "title": Path(args["path"]).name}, mode)
    if body.get("sync") is True:
        try:
            link = await run_in_threadpool(handoff_watch.set_link, args["path"], args.get("item"), True)
        except HTTPException as error:
            link = {"on": False, "error": str(error.detail)}
        if isinstance(result, dict):
            result = {**result, "sync": link}
    return result


@router.get("/sync")
def get_sync(request: Request) -> dict:
    window_key.require(request)
    return {"links": handoff_watch.links()}


@router.post("/sync")
async def post_sync(request: Request) -> dict:
    window_key.require(request)
    body = await _body(request)
    args = _target(body)
    on = body.get("on")
    if not isinstance(on, bool):
        raise HTTPException(400, "on is true or false")
    link = await run_in_threadpool(handoff_watch.set_link, args["path"], args.get("item"), on)
    return {"link": link, "links": handoff_watch.links()}
