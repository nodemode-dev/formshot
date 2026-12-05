"""Plugins: folders with a manifest, run by a Python host process each (0.13.0)."""

from contextlib import asynccontextmanager

from starlette.concurrency import run_in_threadpool

from app.plugins.host import registry
from app.plugins.routes import router

__all__ = ["router", "lifespan", "registry"]


@asynccontextmanager
async def lifespan(_app):
    await run_in_threadpool(registry.boot)
    try:
        yield
    finally:
        await run_in_threadpool(registry.stop_all)
