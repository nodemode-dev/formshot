"""Models and materials handed over by other Form apps (0.5.0).

The family hands work over through two places: the GoF folder (FORMSCULPT_GOF, else Formsculpt/GoF in the home folder),
where FormSculpt and FormFabric write files and gof.json, and FormSurface's exports folder (FORMSURFACE_DATA, else the
data folder its service reports at /api/health, else FormSurface in the home folder). This router watches both while the
window is open, holds what arrives for FormShot, and asks the person in the window before anything is opened. Each app
can be asked about, always allowed or blocked; the choice is kept in handoff.json in the data folder."""

import json
import os
import threading
import time
import urllib.error
import urllib.request
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request

from app import window_key
from app.agent import config

router = APIRouter(prefix="/api/handoff", tags=["handoff"])

APPS = {"formcad": "FormCAD", "formsculpt": "FormSculpt", "formsurface": "FormSurface", "formfabric": "FormFabric"}
CHOICES = ("ask", "allowed", "blocked")
GOF_MANIFEST = "gof.json"
GOF_TARGETS = ("formshot", "any")
SURFACE_PORT = 8766
HEALTH_SECONDS = 30.0
_lock = threading.Lock()
_opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
_health = {"at": -HEALTH_SECONDS, "data": None}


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
        {"id": "gof", "label": "GoF folder", "apps": ["formsculpt", "formfabric"], "folder": str(gof), "found": (gof / GOF_MANIFEST).is_file()},
        {"id": "formsurface", "label": "FormSurface exports", "apps": ["formsurface"], "folder": str(surface), "found": surface.is_dir()},
    ]


@router.get("/apps")
def get_apps(request: Request) -> dict:
    window_key.require(request)
    return {"apps": app_choices(), "names": APPS, "choices": list(CHOICES)}


@router.post("/apps")
async def post_apps(request: Request) -> dict:
    try:
        body = await request.json()
    except ValueError:
        body = {}
    body = body if isinstance(body, dict) else {}
    return {"apps": set_choice(str(body.get("app") or ""), str(body.get("choice") or "")), "names": APPS}
