"""Exchange: exported files for the browser window to download, and model and material uploads of the 0.12.0 formats."""

from fastapi import APIRouter

router = APIRouter(prefix="/api/exchange", tags=["exchange"])
