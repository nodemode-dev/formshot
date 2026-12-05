"""The local scripting channel: a loopback JSON-lines socket for scripts, plugins and live links (0.13.0)."""

from contextlib import asynccontextmanager

from fastapi import APIRouter, Request

from app import window_key
from app.scripting import channel
from app.scripting.observe import NAMES, listen, unlisten

router = APIRouter()
__all__ = ["router", "lifespan", "endpoint", "listen", "unlisten", "NAMES"]


def endpoint() -> dict | None:
    served = channel.channel
    if served.server is None:
        return None
    return {"port": served.port, "token": served.token}


@router.get("/api/scripting")
def scripting_status(request: Request) -> dict:
    window_key.require(request)
    return channel.channel.describe()


@asynccontextmanager
async def lifespan(_app):
    await channel.channel.start()
    try:
        yield
    finally:
        await channel.channel.stop()
