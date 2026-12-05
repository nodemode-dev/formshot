import contextvars
import threading
import time
from typing import Any, Callable

from app.engine import EngineError, EngineUnavailable, engine

NAMES = ("selection", "saved", "opened", "imported", "render_finished", "document_changed")
POLLED = ("render_finished", "imported")
OPENS = ("file.open", "file.new", "file.recover")
IMPORTS = ("file.import", "file.reimport")
FINAL = ("done", "failed")
PREVIEW = ("render.start", "render.status")
CATALOGUE_RETRY = 30.0

SOURCE: contextvars.ContextVar[str] = contextvars.ContextVar("formshot_dispatch_source", default="window")

_listeners: list[Callable[[str, dict], None]] = []
_lock = threading.Lock()
_state: dict[str, Any] = {"content_revision": None, "preview": (None, None), "queue": {}, "imports": {}}
_catalogue: dict[str, Any] = {"reads": set(), "names": set(), "at": 0.0}
_originals: dict[str, Callable] = {}


def listen(fn: Callable[[str, dict], None]) -> None:
    if fn not in _listeners:
        _listeners.append(fn)


def unlisten(fn: Callable[[str, dict], None]) -> None:
    if fn in _listeners:
        _listeners.remove(fn)


def listening() -> int:
    return len(_listeners)


def emit(name: str, data: dict) -> None:
    for fn in list(_listeners):
        try:
            fn(name, data)
        except Exception:
            continue


def _refresh_catalogue() -> None:
    try:
        listed = engine.catalogue()
    except (EngineUnavailable, EngineError):
        return
    commands = listed.get("commands") if isinstance(listed, dict) else listed
    reads, names = set(), set()
    for item in commands if isinstance(commands, list) else []:
        if not isinstance(item, dict) or not isinstance(item.get("name"), str):
            continue
        names.add(item["name"])
        hints = item.get("annotations") if isinstance(item.get("annotations"), dict) else {}
        if hints.get("readOnlyHint") or item.get("readOnly"):
            reads.add(item["name"])
    aliases = listed.get("aliases") if isinstance(listed, dict) else None
    if isinstance(aliases, dict):
        for alias, target in aliases.items():
            names.add(str(alias))
            if target in reads:
                reads.add(str(alias))
    elif isinstance(aliases, list):
        for entry in aliases:
            if isinstance(entry, dict) and isinstance(entry.get("alias") or entry.get("name"), str):
                alias = entry.get("alias") or entry.get("name")
                names.add(alias)
                if entry.get("target") in reads:
                    reads.add(alias)
    _catalogue.update(reads=reads, names=names, at=time.monotonic(), listed=listed)


def warm() -> None:
    if _catalogue.get("listed") is None:
        _refresh_catalogue()


def catalogue():
    listed = _catalogue.get("listed")
    if listed is None:
        _refresh_catalogue()
        listed = _catalogue.get("listed")
    return listed if listed is not None else engine.catalogue()


def known(name: str) -> bool | None:
    if name not in _catalogue["names"] and time.monotonic() - _catalogue["at"] > CATALOGUE_RETRY:
        _refresh_catalogue()
    if not _catalogue["names"]:
        return None
    return name in _catalogue["names"]


def read_only(name: str) -> bool:
    known(name)
    return name in _catalogue["reads"]


def _queue_jobs(result: dict) -> list[dict]:
    jobs = result.get("jobs")
    if isinstance(jobs, list):
        return [j for j in jobs if isinstance(j, dict) and "id" in j and "state" in j and "files" in j]
    if "id" in result and "state" in result and "files" in result:
        return [result]
    return []


def _track_queue(result: dict, out: list) -> None:
    for job in _queue_jobs(result):
        jid, state = job.get("id"), job.get("state")
        before = _state["queue"].get(jid)
        _state["queue"][jid] = state
        if before is not None and before not in FINAL and state in FINAL:
            files = [f.get("path") for f in job.get("files") or [] if isinstance(f, dict)]
            out.append(("render_finished", {"kind": "queue", "job": jid, "state": state, "files": files, "error": job.get("error"),
                                            "label": job.get("label") or ""}))
    if len(_state["queue"]) > 256:
        for jid in [k for k, v in _state["queue"].items() if v in FINAL]:
            _state["queue"].pop(jid, None)


def _track_imports(name: str, args: dict, result: dict, out: list) -> None:
    job, state = result.get("job"), result.get("state")
    if job is None or not isinstance(state, str):
        return
    before = _state["imports"].get(job)
    if state == "running":
        _state["imports"][job] = state
        return
    _state["imports"].pop(job, None)
    if name != "import.status" or before != "running" or state != "done":
        return
    inner = result.get("result") if isinstance(result.get("result"), dict) else {}
    out.append(("imported", {"command": "import.start", "job": job, "path": result.get("path") or args.get("path"), "created": inner.get("created") or []}))


def _track_preview(name: str, result: dict, out: list) -> None:
    job, state = result.get("job"), result.get("state")
    if not isinstance(state, str):
        return
    if result.get("preparing") or (name == "render.start" and state == "idle"):
        state = "running"
    last_state = _state["preview"][1]
    _state["preview"] = (job, state)
    if state == "converged" and (name == "render.start" or last_state == "running"):
        out.append(("render_finished", {"kind": "preview", "job": job, "samples": result.get("samples_done"),
                                        "width": result.get("width"), "height": result.get("height")}))


def classify(name: str, args: dict | None, result, meta, source: str) -> list[tuple[str, dict]]:
    args = args if isinstance(args, dict) else {}
    out: list[tuple[str, dict]] = []
    if not isinstance(result, dict):
        return out
    reads = read_only(name)
    failed = result.get("ok") is False
    with _lock:
        revision = meta.get("content_revision") if isinstance(meta, dict) else None
        moved = False
        if isinstance(revision, int):
            last = _state["content_revision"]
            moved = revision > last if last is not None else not reads and not failed and result.get("change") not in (None, "none")
            _state["content_revision"] = revision if last is None else max(last, revision)
        elif not reads and not failed:
            moved = result.get("change") not in (None, "none")
        if name in PREVIEW:
            _track_preview(name, result, out)
        elif name.startswith("import."):
            _track_imports(name, args, result, out)
        if name.startswith("render.") or name.endswith((".render", ".render_all")) or name == "video.encode":
            _track_queue(result, out)
    if failed:
        return out
    if name in OPENS:
        out.append(("opened", {"command": name, "path": result.get("path") or args.get("path"), "title": result.get("title"), "source": source}))
    elif name in IMPORTS:
        out.append(("imported", {"command": name, "path": args.get("path"), "created": result.get("created") or [], "source": source}))
    elif name == "file.save":
        out.append(("saved", {"path": result.get("path") or args.get("path"), "source": source}))
    elif name == "render.still":
        out.append(("render_finished", {"kind": "still", "path": result.get("path"), "width": result.get("width"), "height": result.get("height"),
                                        "seconds": result.get("seconds")}))
    if not reads and isinstance(result.get("selection"), list):
        out.append(("selection", {"selection": result["selection"], "command": name, "source": source}))
    if moved:
        out.append(("document_changed", {"command": name, "change": result.get("change"), "content_revision": revision, "source": source}))
    return out


def observe(name: str, args: dict | None, result, meta, source: str | None = None) -> None:
    try:
        found = classify(name, args, result, meta, source or SOURCE.get())
    except Exception:
        return
    for event, data in found:
        emit(event, data)


def pending() -> list[tuple[str, dict]]:
    with _lock:
        calls = []
        if _state["preview"][1] == "running":
            calls.append(("render.status", {}))
        if any(v not in FINAL for v in _state["queue"].values()):
            calls.append(("render.queue_list", {}))
        calls += [("import.status", {"job": job}) for job, state in _state["imports"].items() if state == "running"]
        return calls


def poll_once() -> None:
    for name, args in pending():
        try:
            engine.dispatch(name, args)
        except (EngineUnavailable, EngineError):
            if name == "import.status":
                with _lock:
                    _state["imports"].pop(args.get("job"), None)
            continue


def _dispatch(name: str, args: dict | None = None):
    result, meta = _originals["dispatch_meta"](name, args)
    observe(name, args, result, meta)
    return result


def _dispatch_meta(name: str, args: dict | None = None):
    result, meta = _originals["dispatch_meta"](name, args)
    observe(name, args, result, meta)
    return result, meta


def _dispatch_outside(name: str, args: dict | None, source: str):
    token = SOURCE.set(source)
    try:
        return _originals["dispatch_outside"](name, args, source)
    finally:
        SOURCE.reset(token)


def install() -> None:
    if _originals:
        return
    _originals.update(dispatch=engine.dispatch, dispatch_meta=engine.dispatch_meta, dispatch_outside=engine.dispatch_outside)
    engine.dispatch = _dispatch
    engine.dispatch_meta = _dispatch_meta
    engine.dispatch_outside = _dispatch_outside


def uninstall() -> None:
    for attr in ("dispatch", "dispatch_meta", "dispatch_outside"):
        engine.__dict__.pop(attr, None)
    _originals.clear()
