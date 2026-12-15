"""Video: finding or downloading the family's ffmpeg and serving the movies the engine writes (0.9.0).

The download runs only when the window (or `python -m app.routers.video fetch`) asks for it, never on startup. It
installs the Form family's LGPL build into the folder every Form app shares, where the engine finds it on its next
encode; FORMSHOT_FFMPEG still comes first for the engine when it is set."""

import json
import sys
import threading
import time
from pathlib import Path

from fastapi import APIRouter, HTTPException, Query, Request
from fastapi.responses import FileResponse
from starlette.concurrency import run_in_threadpool

from app import android, ffmpeg_fetch, window_key
from app.routers.cad import FetchError

router = APIRouter(prefix="/api/video", tags=["video"])

MOVIES = {".mp4": "video/mp4", ".webm": "video/webm", ".mov": "video/quicktime", ".gif": "image/gif"}

_lock = threading.Lock()
_job = {"state": "idle", "stage": "", "fraction": 0.0, "message": "", "release": ffmpeg_fetch.RELEASE}


def _set(state: str, stage: str, fraction: float, message: str) -> None:
    with _lock:
        _job.update(state=state, stage=stage, fraction=round(max(0.0, min(1.0, fraction)), 4), message=message, at=time.time())
        snapshot = dict(_job)
    try:
        from app.agent import events

        events.publish("video.ffmpeg", **snapshot)
    except Exception:
        pass


def _run() -> None:
    last = {"at": 0.0, "stage": ""}

    def report(stage: str, fraction: float, message: str) -> None:
        now = time.monotonic()
        if stage != last["stage"] or now - last["at"] > 0.25 or fraction >= 1.0:
            last.update(at=now, stage=stage)
            _set("done" if stage == "done" else "running", stage, fraction, message)

    try:
        ffmpeg_fetch.install(report)
    except FetchError as error:
        _set("failed", "", 0.0, str(error))
    except Exception as error:
        _set("failed", "", 0.0, f"ffmpeg could not be installed ({error}). Nothing was installed.")


def engine_status() -> dict:
    try:
        from app.engine import EngineError, EngineUnavailable, engine

        try:
            return engine.dispatch("video.ffmpeg", {})
        except (EngineError, EngineUnavailable) as error:
            return {"found": False, "reason": f"The engine could not be asked ({error})."}
    except Exception as error:
        return {"found": False, "reason": f"The engine could not be asked ({error})."}


def status() -> dict:
    with _lock:
        job = dict(_job)
    return {"engine": engine_status(), "published": ffmpeg_fetch.published(), "installed": ffmpeg_fetch.installed(), "fetch": job}


@router.get("/ffmpeg")
async def ffmpeg_status() -> dict:
    return await run_in_threadpool(status)


@router.post("/ffmpeg/fetch")
async def ffmpeg_fetch_start(request: Request) -> dict:
    window_key.require(request)
    android.refuse_http(android.DOWNLOADS.format(what="Writing movie files with ffmpeg"))
    try:
        ffmpeg_fetch.pins()
    except FetchError as error:
        raise HTTPException(409, str(error)) from None
    with _lock:
        if _job["state"] == "running":
            return {"started": False, "fetch": dict(_job)}
        _job.update(state="running", stage="record", fraction=0.0, message="Starting.")
    threading.Thread(target=_run, name="ffmpeg-fetch", daemon=True).start()
    with _lock:
        return {"started": True, "fetch": dict(_job)}


def movie_file(path: str) -> Path:
    p = Path(path).expanduser()
    if not p.is_absolute():
        raise HTTPException(400, "path must be an absolute path")
    if p.suffix.lower() not in MOVIES:
        raise HTTPException(400, f"{p.name} is not a movie ({', '.join(sorted(MOVIES))})")
    if not p.is_file():
        raise HTTPException(404, f"{p} does not exist")
    return p


@router.get("/movie")
async def movie(path: str = Query(..., min_length=1, max_length=4096)):
    p = movie_file(path)
    return FileResponse(p, media_type=MOVIES[p.suffix.lower()], filename=p.name)


def main(argv: list[str]) -> int:
    command = argv[0] if argv else "status"
    if command == "status":
        print(json.dumps({"published": ffmpeg_fetch.published(), "installed": ffmpeg_fetch.installed()}, indent=2))
        return 0
    if command != "fetch":
        print("usage: python -m app.routers.video [status|fetch]", file=sys.stderr)
        return 2

    def report(stage: str, fraction: float, message: str) -> None:
        if stage != "download" or fraction in (0.0, 1.0):
            print(f"[formshot] {stage:8} {fraction * 100:5.1f}%  {message}", flush=True)

    try:
        where = ffmpeg_fetch.install(report)
    except FetchError as error:
        print(f"[formshot] error: {error}", file=sys.stderr)
        return 1
    print(f"[formshot] ffmpeg ready: {where / ffmpeg_fetch.program_name()}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
