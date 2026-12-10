import asyncio
import secrets
import time
import unicodedata

from fastapi import APIRouter, HTTPException, Request
from starlette.concurrency import run_in_threadpool

from app import settings, window_key
from app.agent import events, paths
from app.engine import engine

router = APIRouter()
LIVE_SECONDS = 4.0
ASK_SECONDS = 90.0
OFFERS = ["deny", "once", "always"]
ANSWERS = set(OFFERS)
BLOCKED = "The person has blocked outside agents in FormShot's settings. Do not retry unless they ask you to."
NO_WINDOW = "The FormShot window is not open, so nobody can approve outside agents. Ask the person to open FormShot and allow agents there, then retry."
NO_ANSWER = "Nobody answered the permission prompt in the FormShot window. Ask the person to allow outside agents there, then retry."
DECLINED = "The person declined this request in the FormShot window. Do not retry unless they ask you to."
HEADLESS_REFUSED = ("This FormShot service runs without a window and the person's settings refuse changes from outside agents there "
                    "(Agents and scripting: agents.headless is refuse). Reading the scene still works; ask the person to allow agents, then retry.")

NAME_MAX = 60
HIDDEN = frozenset({"Cc", "Cf", "Zl", "Zp", "Co", "Cs", "Cn"})
_last_poll = 0.0
_waiting: dict[str, dict] = {}


def seen() -> None:
    global _last_poll
    _last_poll = time.monotonic()


def window_live() -> bool:
    return time.monotonic() - _last_poll <= LIVE_SECONDS or events.watching() > 0


def public(request: dict) -> dict:
    return {k: request[k] for k in ("id", "agent", "what", "offers", "always", "expires", "escape", "kind") if k in request}


def pending() -> list[dict]:
    return [public(r) for r in _waiting.values()]


def blocked() -> bool:
    return settings.agents_choice() == "blocked"


def shown(text: str) -> str:
    return "".join(f"\\u{{{ord(ch):04x}}}" if unicodedata.category(ch) in HIDDEN else ch for ch in text)


def asker(agent: str) -> str:
    name = shown(unicodedata.normalize("NFKC", str(agent or "agent")))
    return f"Outside agent: {name[:NAME_MAX]}"


async def permit(agent: str, what: str) -> str | None:
    choice = settings.agents_choice()
    if choice == "blocked":
        return BLOCKED
    if choice == "allowed":
        return None
    if paths.headless():
        return None if settings.headless_choice() == "allow" else HEADLESS_REFUSED
    if not window_live():
        return NO_WINDOW
    rid = secrets.token_urlsafe(12)
    request = {"id": rid, "agent": asker(agent), "what": shown(what), "offers": OFFERS, "always": "all",
               "expires": int((time.time() + ASK_SECONDS) * 1000), "escape": "deny", "event": asyncio.Event(), "answer": None}
    _waiting[rid] = request
    events.publish("consent.asked", request=public(request))
    try:
        await asyncio.wait_for(request["event"].wait(), ASK_SECONDS)
    except asyncio.TimeoutError:
        return NO_ANSWER
    except asyncio.CancelledError:
        raise
    finally:
        if _waiting.pop(rid, None) is not None:
            events.publish("consent.withdrawn", id=rid)
    return None if request["answer"] in ("once", "always") else DECLINED


def answer(rid: str, reply: str) -> dict:
    request = _waiting.get(rid)
    if request is None:
        raise HTTPException(404, "That request is no longer waiting")
    if reply not in ANSWERS:
        raise HTTPException(400, f"answer is one of {', '.join(OFFERS)}")
    if reply == "always":
        if request.get("always") == "none":
            reply = "once"
        else:
            settings.write({"agents": "allowed"})
    request["answer"] = reply
    _waiting.pop(rid, None)
    request["event"].set()
    events.publish("consent.answered", id=rid, answer=reply)
    return {"ok": True, "id": rid, "answer": reply, "choice": settings.agents_choice()}


async def outside(agent: str, name: str, args: dict, tab: bool = False) -> tuple[dict, str | None]:
    if blocked():
        return args, BLOCKED
    refused = paths.person_only(name, args)
    if refused:
        return args, refused
    if paths.headless():
        args = await run_in_threadpool(paths.prepare, name, args)
        refused = await run_in_threadpool(paths.refusal, name, args)
        if refused:
            return args, refused
    if tab or await run_in_threadpool(engine.read_only, name):
        return args, None
    return args, await permit(agent, f"run {name} in FormShot")


@router.get("/api/agent/consent")
def consent_state(request: Request) -> dict:
    window_key.require(request)
    seen()
    return {"choice": settings.agents_choice(), "changedOutside": False, "requests": pending()}


@router.post("/api/agent/consent/{rid}")
async def consent_answer(rid: str, request: Request) -> dict:
    try:
        body = await request.json()
    except ValueError:
        body = {}
    reply = body.get("answer") if isinstance(body, dict) else None
    return answer(rid, str(reply or ""))


@router.post("/api/agent/consent-choice")
async def consent_choice(request: Request) -> dict:
    try:
        body = await request.json()
    except ValueError:
        body = {}
    choice = body.get("choice") if isinstance(body, dict) else None
    if choice not in settings.CHOICES:
        raise HTTPException(400, f"choice is one of {', '.join(settings.CHOICES)}")
    settings.write({"agents": choice})
    return {"choice": settings.agents_choice()}
