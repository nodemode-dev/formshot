"""/api/denoise/oidn: whether Open Image Denoise is here, and its download as a job (0.8.0)."""

import threading
import time

from fastapi import APIRouter, HTTPException, Request
from starlette.concurrency import run_in_threadpool

from app import android, window_key
from app.cad_fetch import FetchError, host_triple
from app.oidn_fetch import TAG, install, installed, oidn_dir, published, target_of

router = APIRouter(prefix="/api/denoise", tags=["denoise"])

_lock = threading.Lock()
_job = {"state": "idle", "stage": "", "fraction": 0.0, "message": "", "tag": TAG}


def _set(state: str, stage: str, fraction: float, message: str) -> None:
    with _lock:
        _job.update(state=state, stage=stage, fraction=round(max(0.0, min(1.0, fraction)), 4), message=message, at=time.time())
        snapshot = dict(_job)
    try:
        from app.agent import events

        events.publish("denoise.oidn", **snapshot)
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
        install(report)
    except FetchError as error:
        _set("failed", "", 0.0, str(error))
    except Exception as error:
        _set("failed", "", 0.0, f"Open Image Denoise could not be installed ({error}). Nothing was installed.")


def engine_status(probe: bool = False) -> dict:
    try:
        from app.engine import EngineError, EngineUnavailable, engine

        try:
            return engine.dispatch("denoise.oidn_status", {"probe": True} if probe else {})
        except (EngineError, EngineUnavailable) as error:
            return {"found": False, "reason": f"The engine could not be asked ({error})."}
    except Exception as error:
        return {"found": False, "reason": f"The engine could not be asked ({error})."}


def status(probe: bool = False) -> dict:
    with _lock:
        job = dict(_job)
    return {
        "engine": engine_status(probe),
        "published": published(),
        "installed": installed(),
        "cache": str(oidn_dir()),
        "fetch": job,
    }


@router.get("/oidn")
async def oidn_status(probe: bool = False) -> dict:
    return await run_in_threadpool(status, probe)


@router.post("/oidn/fetch")
async def oidn_fetch(request: Request) -> dict:
    window_key.require(request)
    android.refuse_http(android.DOWNLOADS.format(what="The Open Image Denoise download"))
    try:
        target_of(host_triple())
    except FetchError as error:
        raise HTTPException(409, str(error)) from None
    with _lock:
        if _job["state"] == "running":
            return {"started": False, "fetch": dict(_job)}
        _job.update(state="running", stage="record", fraction=0.0, message="Starting.")
    threading.Thread(target=_run, name="oidn-fetch", daemon=True).start()
    with _lock:
        return {"started": True, "fetch": dict(_job)}
