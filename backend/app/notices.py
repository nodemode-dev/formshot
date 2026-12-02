import sys
from pathlib import Path

from fastapi import APIRouter, HTTPException
from fastapi.responses import PlainTextResponse

from app.agent import config

NAME = "THIRD-PARTY-NOTICES.txt"
LIMIT = 16 * 1024 * 1024
router = APIRouter()


def notices_path() -> Path:
    chosen = config.env("NOTICES")
    if chosen:
        return Path(chosen).expanduser()
    unpacked = getattr(sys, "_MEIPASS", None)
    if unpacked:
        return Path(unpacked) / NAME
    return Path(__file__).resolve().parents[2] / NAME


@router.get("/api/notices", response_class=PlainTextResponse)
def notices() -> PlainTextResponse:
    path = notices_path()
    try:
        if path.stat().st_size > LIMIT:
            raise HTTPException(413, f"{NAME} is larger than this engine serves")
        text = path.read_text(encoding="utf-8", errors="replace")
    except (FileNotFoundError, NotADirectoryError):
        raise HTTPException(404, f"This build has no {NAME}") from None
    except OSError as error:
        raise HTTPException(500, f"{NAME} could not be read: {error.strerror or error}") from None
    return PlainTextResponse(text, headers={"Cache-Control": "no-store"})
