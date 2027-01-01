"""/api/cad/worker: whether FormCAD's kernel worker is here, and its download as a job (0.5.0)."""

import threading
import time

from fastapi import APIRouter, HTTPException, Request
from starlette.concurrency import run_in_threadpool

from app import android, window_key
from app.cad_fetch import TAG, FetchError, host_triple, install, installed, load_record, published, target_of, workers_dir

router = APIRouter(prefix="/api/cad", tags=["cad"])

_lock = threading.Lock()
_job = {"state": "idle", "stage": "", "fraction": 0.0, "message": "", "tag": TAG}


def _set(state: str, stage: str, fraction: float, message: str) -> None:
    with _lock:
        _job.update(state=state, stage=stage, fraction=round(max(0.0, min(1.0, fraction)), 4), message=message, at=time.time())
        snapshot = dict(_job)
    try:
        from app.agent import events

        events.publish("cad.worker", **snapshot)
    except Exception:
        pass


def _run() -> None:
    last = {"at": 0.0, "stage": ""}

    def report(stage: str, fraction: float, message: str) -> None:
        now = time.monotonic()
        if stage != last["stage"] or now - last["at"] > 0.25 or fraction >= 1.0:
            last.update(at=now, stage=stage)
            _set("running" if stage != "done" else "done", stage, fraction, message)

    try:
        install(report)
    except FetchError as error:
        _set("failed", "", 0.0, str(error))
    except Exception as error:
        _set("failed", "", 0.0, f"The worker could not be installed ({error}). Nothing was installed.")


def engine_status(probe: bool = False) -> dict:
    try:
        from app.engine import EngineError, EngineUnavailable, engine

        try:
            return engine.dispatch("cad.status", {"probe": True} if probe else {})
        except (EngineError, EngineUnavailable) as error:
            return {"available": False, "reason": f"The engine could not be asked ({error})."}
    except Exception as error:
        return {"available": False, "reason": f"The engine could not be asked ({error})."}


def status(allow_network: bool = True, probe: bool = False) -> dict:
    with _lock:
        job = dict(_job)
    return {
        "worker": engine_status(probe),
        "published": published(allow_network),
        "installed": installed(),
        "cache": str(workers_dir()),
        "fetch": job,
    }


@router.get("/worker")
async def worker_status(probe: bool = False) -> dict:
    return await run_in_threadpool(status, True, probe)


@router.post("/worker/fetch")
async def worker_fetch(request: Request) -> dict:
    window_key.require(request)
    android.refuse_http(android.DOWNLOADS.format(what="Reading STEP and IGES files"))
    with _lock:
        if _job["state"] == "running":
            return {"started": False, "fetch": dict(_job)}

    def check() -> dict:
        try:
            return target_of(load_record(), host_triple())
        except FetchError as error:
            raise HTTPException(409, str(error)) from None

    await run_in_threadpool(check)
    with _lock:
        if _job["state"] == "running":
            return {"started": False, "fetch": dict(_job)}
        _job.update(state="running", stage="record", fraction=0.0, message="Starting.")
    threading.Thread(target=_run, name="cad-worker-fetch", daemon=True).start()
    with _lock:
        return {"started": True, "fetch": dict(_job)}
