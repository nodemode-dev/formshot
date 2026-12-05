"""The local scripting channel: a loopback JSON-lines socket for scripts, plugins and live links (0.13.0)."""

from contextlib import asynccontextmanager

from fastapi import APIRouter

router = APIRouter()


@asynccontextmanager
async def lifespan(_app):
    yield
