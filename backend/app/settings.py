import json
import re
import threading

from fastapi import APIRouter, HTTPException, Request

from app import window_key
from app.agent import config

router = APIRouter()
UI_KEY = re.compile(r"^(formshot[._][\w.:-]{1,100}|nodemode_ui_settings)$")
CHOICES = ("ask", "allowed", "blocked")
HEADLESS = "agents.headless"
HEADLESS_CHOICES = ("allow", "refuse")
MCP_PROFILE = "agents.mcp_profile"
MCP_PROFILES = ("standard", "full", "restricted")
SCRIPTING = "scripting.enabled"
CORRECTIVES = "characters.mhr_correctives"
TEXT = {"author": 120, "locale": 20, "theme": 40, "units": 10, "defaultTemplate": 80, "codexBin": 4000, "cursorBin": 4000, "antigravityBin": 4000, "grokBin": 4000,
        "opencodeBin": 4000, "ollamaBin": 4000}
FLAGS = ("autosave", "reduceMotion")
UI_LIMIT = 400
UI_VALUE = 65536
_lock = threading.Lock()


def path():
    return config.data_dir() / "settings.json"


def stored() -> dict:
    try:
        found = json.loads(path().read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return found if isinstance(found, dict) else {}


def read() -> dict:
    values = stored()
    if values.get("agents") not in CHOICES:
        values["agents"] = "ask"
    if values.get(HEADLESS) not in HEADLESS_CHOICES:
        values[HEADLESS] = "allow"
    if values.get(MCP_PROFILE) not in MCP_PROFILES:
        values[MCP_PROFILE] = "standard"
    if not isinstance(values.get(SCRIPTING), bool):
        values[SCRIPTING] = True
    values[CORRECTIVES] = values.get(CORRECTIVES) is True
    return values


def agents_choice() -> str:
    return read()["agents"]


def headless_choice() -> str:
    return read()[HEADLESS]


def mcp_profile() -> str:
    return read()[MCP_PROFILE]


def scripting_enabled() -> bool:
    return read()[SCRIPTING]


def mhr_correctives() -> bool:
    return read()[CORRECTIVES]


def clean(patch: dict, current: dict) -> dict:
    out: dict = {}
    for key, limit in TEXT.items():
        if key in patch:
            out[key] = str(patch[key] or "").strip()[:limit] if isinstance(patch[key], (str, type(None))) else ""
    for key in FLAGS:
        if key in patch:
            out[key] = bool(patch[key])
    if "agents" in patch:
        if patch["agents"] not in CHOICES:
            raise HTTPException(400, f"agents is one of {', '.join(CHOICES)}")
        out["agents"] = patch["agents"]
    for key, allowed in ((HEADLESS, HEADLESS_CHOICES), (MCP_PROFILE, MCP_PROFILES)):
        if key in patch:
            if patch[key] not in allowed:
                raise HTTPException(400, f"{key} is one of {', '.join(allowed)}")
            out[key] = patch[key]
    if SCRIPTING in patch:
        out[SCRIPTING] = bool(patch[SCRIPTING])
    if CORRECTIVES in patch:
        out[CORRECTIVES] = patch[CORRECTIVES] is True
    if "keys" in patch:
        keys = patch["keys"] if isinstance(patch["keys"], dict) else {}
        out["keys"] = {str(cid)[:120]: [str(k)[:40] for k in combos][:4] for cid, combos in list(keys.items())[:2000] if isinstance(combos, list)}
    if "render" in patch:
        render = patch["render"] if isinstance(patch["render"], dict) else {}
        out["render"] = {str(k)[:60]: v for k, v in list(render.items())[:100] if isinstance(v, (str, int, float, bool)) and (not isinstance(v, str) or len(v) <= 400)}
    if "ui" in patch:
        ui = dict(current.get("ui")) if isinstance(current.get("ui"), dict) else {}
        for k, v in (patch["ui"] if isinstance(patch["ui"], dict) else {}).items():
            if not UI_KEY.match(str(k)):
                continue
            if v is None:
                ui.pop(k, None)
            elif isinstance(v, str) and len(v) <= UI_VALUE:
                ui[k] = v
        out["ui"] = dict(list(ui.items())[-UI_LIMIT:])
    return out


def write(patch: dict) -> dict:
    with _lock:
        current = stored()
        merged = {**current, **clean(patch, current)}
        part = path().with_name("settings.json.part")
        part.write_text(json.dumps(merged, indent=2), encoding="utf-8")
        part.replace(path())
    return read()


@router.get("/api/settings")
def get_settings(request: Request) -> dict:
    window_key.require(request)
    return read()


@router.post("/api/settings")
async def set_settings(request: Request) -> dict:
    try:
        patch = await request.json()
    except ValueError as error:
        raise HTTPException(400, "Send a JSON object") from error
    if not isinstance(patch, dict):
        raise HTTPException(400, "Send a JSON object")
    return write(patch)
