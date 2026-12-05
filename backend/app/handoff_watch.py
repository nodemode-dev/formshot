"""Keep in sync for hand-offs (0.13.0).

A hand-off the person marked "Keep in sync" in the window is watched here: when its model file changes and settles, it is
read again with file.reimport on the nodes that came from it, so part ids, materials and placement stay and the change is
one undo step. Nothing runs while no window is live, while the app is blocked, or while the document has an import job,
a render queue at work or an open history group. Links live under "sync" in handoff.json beside the app choices."""

import base64
import io
import json
import threading
import time
import zipfile
from pathlib import Path

from fastapi import HTTPException

from app.agent import events
from app.engine import EngineError, EngineUnavailable, engine
from app.routers import handoff as hand

TICK = 1.0
SETTLE = 1.5
ZIP_SUFFIXES = (".3mf", ".usdz", ".zip")
_runtime: dict[str, dict] = {}
_thread: dict = {"thread": None}
_guard = threading.Lock()


def _same(a: str, b: str) -> bool:
    if a == b:
        return True
    try:
        return Path(a).resolve() == Path(b).resolve()
    except OSError:
        return False


def _stored_links() -> dict:
    found = hand.stored().get("sync")
    return found if isinstance(found, dict) else {}


def _write_link(file: str, values: dict | None) -> None:
    with hand._lock:
        stored = hand.stored()
        links = stored.get("sync") if isinstance(stored.get("sync"), dict) else {}
        if values is None:
            links.pop(file, None)
        else:
            links[file] = values
        stored["sync"] = links
        hand._save(stored)


def _gof_mark(folder: Path, item: str | None) -> str:
    if not item:
        return ""
    try:
        manifest = json.loads((folder / hand.GOF_MANIFEST).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return ""
    for entry in manifest.get("objects") or [] if isinstance(manifest, dict) else []:
        if isinstance(entry, dict) and str(entry.get("file") or "") == item:
            return f"{entry.get('revision')}:{entry.get('sent')}"
    return ""


def signature(link: dict) -> str | None:
    try:
        st = Path(link["file"]).stat()
    except OSError:
        return None
    mark = _gof_mark(Path(link["path"]), link.get("item")) if link.get("item") else ""
    return f"{st.st_mtime_ns}:{st.st_size}:{mark}"


def complete(file: Path) -> bool:
    try:
        size = file.stat().st_size
        with file.open("rb") as f:
            head = f.read(12)
            suffix = file.suffix.lower()
            if suffix == ".glb":
                return len(head) == 12 and head[:4] == b"glTF" and int.from_bytes(head[8:12], "little") == size
            if suffix in ZIP_SUFFIXES:
                f.seek(max(0, size - 65557))
                return b"PK\x05\x06" in f.read()
    except OSError:
        return False
    return size > 0


def _state(file: str) -> dict:
    return _runtime.setdefault(file, {"state": "watching", "reason": None, "error": None, "seen": None, "since": 0.0, "failed": None, "absent": None})


def _public(file: str, link: dict) -> dict:
    rt = _runtime.get(file) or {}
    state = rt.get("state", "watching") if link.get("on") else "off"
    return {
        "file": file, "path": link.get("path"), "item": link.get("item"), "app": link.get("app"), "app_name": link.get("app_name"),
        "title": link.get("title"), "on": bool(link.get("on")), "state": state, "reason": rt.get("reason") if link.get("on") else None,
        "error": rt.get("error") if link.get("on") else None, "updated": link.get("updated"),
    }


def _set(file: str, link: dict, state: str, reason: str | None = None, error: str | None = None) -> None:
    rt = _state(file)
    if (rt["state"], rt["reason"], rt["error"]) == (state, reason, error):
        return
    rt.update(state=state, reason=reason, error=error)
    events.publish("handoff.sync", link=_public(file, link))


def links() -> list[dict]:
    return [_public(f, l) for f, l in sorted(_stored_links().items(), key=lambda kv: str(kv[1].get("title") or kv[0]).lower())]


def find(file: str | None) -> dict | None:
    if not file:
        return None
    for f, link in _stored_links().items():
        if _same(f, file):
            return _public(f, link)
    return None


def linked(file: str | None) -> bool:
    found = find(file)
    return bool(found and found["on"])


def _inspect(path: str, item) -> dict:
    args = {"path": path, "read": False}
    if item not in (None, ""):
        args["item"] = item
    result = hand.run_engine("handoff.inspect", args)
    return result if isinstance(result, dict) else {}


def set_link(path: str, item, on: bool) -> dict:
    path = str(path or "").strip()
    if not path:
        raise HTTPException(400, "Give path: the file or folder another Form app wrote")
    found = _inspect(path, item)
    model = found.get("model") or (found.get("path") if found.get("kind") == "model" else None)
    if found.get("materials_only") or not model:
        raise HTTPException(400, "Maps without a mesh cannot be kept in sync; open them again to take a newer version")
    file = str(model)
    entry = found.get("entry") if isinstance(found.get("entry"), dict) else {}
    old = next((l for f, l in _stored_links().items() if _same(f, file)), None)
    link = {
        "file": file, "path": path, "item": str(entry.get("file") or item) if found.get("kind") == "gof_folder" else None,
        "app": found.get("app"), "app_name": found.get("app_name") or found.get("writer") or "", "title": found.get("title") or Path(file).name,
        "on": bool(on), "applied": (old or {}).get("applied"), "updated": (old or {}).get("updated"),
    }
    if on:
        link["applied"] = signature(link)
        _runtime.pop(file, None)
    _write_link(file, link)
    events.publish("handoff.sync", link=_public(file, link))
    if on:
        ensure()
    return _public(file, link)


def _busy(transport, summary: dict) -> str | None:
    history = summary.get("history") if isinstance(summary.get("history"), dict) else {}
    if int(history.get("group_depth") or 0) > 0:
        return "group"
    jobs = transport.dispatch("import.status", {})
    if any(isinstance(j, dict) and j.get("state") == "running" for j in (jobs or {}).get("jobs") or []):
        return "import"
    queue = transport.dispatch("render.queue_list", {}) or {}
    for job in queue.get("jobs") or []:
        state = job.get("state") if isinstance(job, dict) else None
        if state in ("running", "writing") or (state == "queued" and not queue.get("paused")):
            return "render"
    return None


def _document_key(summary: dict) -> str:
    doc = summary.get("document") if isinstance(summary.get("document"), dict) else {}
    return f"{summary.get('content_revision')}|{doc.get('path')}|{doc.get('title')}|{json.dumps(summary.get('counts'), sort_keys=True)}"


def _nodes_from(transport, file: str) -> list[str]:
    snap = transport.dispatch("file.snapshot", {}) or {}
    data = base64.b64decode(snap.get("fshot_b64") or "")
    with zipfile.ZipFile(io.BytesIO(data)) as z:
        scene = json.loads(z.read("scene.json"))
    nodes = scene.get("nodes") if isinstance(scene.get("nodes"), dict) else {}
    out = []
    for nid, node in nodes.items():
        meta = node.get("metadata") if isinstance(node, dict) and isinstance(node.get("metadata"), dict) else {}
        source = meta.get("source.path")
        if not source or not _same(str(source), file):
            continue
        parent = node.get("parent")
        above = nodes.get(str(parent)) if parent is not None else None
        above_meta = above.get("metadata") if isinstance(above, dict) and isinstance(above.get("metadata"), dict) else {}
        if not above_meta.get("source.path") or not _same(str(above_meta["source.path"]), file):
            out.append(str(nid))
    return out


def _first_error(reply: dict) -> str | None:
    for f in reply.get("files") or []:
        if isinstance(f, dict) and isinstance(f.get("error"), dict):
            return str(f["error"].get("message") or "the file could not be read")
    return None


def _apply(file: str, link: dict, sig: str) -> None:
    rt = _state(file)
    with engine.lock:
        transport = engine._connect()
        summary = transport.dispatch("scene.summary", {}) or {}
        reason = _busy(transport, summary)
        if reason:
            _set(file, link, "paused", reason)
            return
        key = _document_key(summary)
        if rt.get("absent") == key:
            return
        nodes = _nodes_from(transport, file)
        if not nodes:
            rt["absent"] = key
            _set(file, link, "absent")
            return
        rt["absent"] = None
        _set(file, link, "syncing")
        reply = transport.dispatch("file.reimport", {"nodes": nodes}) or {}
    error = _first_error(reply)
    if error and reply.get("change") == "none":
        rt["failed"] = sig
        _set(file, link, "error", error=error)
        return
    link = {**link, "applied": sig, "updated": int(time.time() * 1000)}
    _write_link(file, link)
    rt["failed"] = None
    events.publish("document.changed", source="handoff", command="file.reimport", change=reply.get("change"), revision=reply.get("revision"))
    events.publish("handoff.synced", file=file, app=link.get("app"), app_name=link.get("app_name"), title=link.get("title"),
                   matched=reply.get("matched"), added=reply.get("added"), hidden=reply.get("hidden"), updated=reply.get("updated"), error=error)
    _set(file, link, "watching")


def step() -> None:
    choices = hand.app_choices()
    for file, link in _stored_links().items():
        if not link.get("on"):
            continue
        rt = _state(file)
        if choices.get(link.get("app") or "") == "blocked":
            _set(file, link, "blocked")
            continue
        sig = signature(link)
        if sig is None:
            rt["seen"] = None
            _set(file, link, "missing")
            continue
        now = time.monotonic()
        if sig != rt["seen"]:
            rt["seen"], rt["since"] = sig, now
        if sig == link.get("applied"):
            _set(file, link, "watching")
            continue
        if sig == rt["failed"]:
            continue
        try:
            changed = Path(file).stat().st_mtime
        except OSError:
            continue
        if now - rt["since"] < SETTLE or time.time() - changed < SETTLE:
            _set(file, link, "waiting")
            continue
        if not complete(Path(file)):
            _set(file, link, "writing")
            continue
        try:
            _apply(file, link, sig)
        except (EngineError, EngineUnavailable, HTTPException, OSError, ValueError, zipfile.BadZipFile) as error:
            rt["failed"] = sig
            _set(file, link, "error", error=str(getattr(error, "detail", None) or error))


def _loop() -> None:
    while True:
        time.sleep(TICK)
        if not hand._window_live():
            continue
        try:
            step()
        except Exception:
            continue


def ensure() -> None:
    with _guard:
        if _thread["thread"] is None:
            _thread["thread"] = threading.Thread(target=_loop, name="formshot-handoff-sync", daemon=True)
            _thread["thread"].start()
