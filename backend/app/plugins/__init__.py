"""Plugins: folders with a manifest, run by a Python host process each (0.13.0)."""

from contextlib import asynccontextmanager

from fastapi import APIRouter

router = APIRouter()


@asynccontextmanager
async def lifespan(_app):
    yield
