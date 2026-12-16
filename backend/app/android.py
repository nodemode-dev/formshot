"""What FormShot for Android does not do, in its own words (CONTRACTS.md C5). Android does not let an app start a program
it downloaded or a program of the device's shell, so everything that runs another program says so plainly; the engine,
rendering, materials, lighting, import and export, the library and Chat through a provider all work there."""

from fastapi import HTTPException

from app.agent import config
from app.agent.commands import CommandError

TERMINAL = ("FormShot for Android has no terminal of its own. Claude Code, Codex, OpenCode and Grok Build run in Termux: "
            "the Termux tab of the agent dock lists the ones it finds there, and Chat answers through the provider chosen in Preferences.")
CHAT = ("Chat in FormShot for Android answers through a language model provider: choose one under Preferences, Agents, Providers "
        "and set Chat answers with to The chosen provider. Claude Code itself runs in Termux.")
PLUGINS = "Plugins are not available in FormShot for Android: each plugin runs as a Python program of its own, which Android does not allow."
DOWNLOADS = ("{what} is not available in FormShot for Android: Android does not let an app run a program it downloads. "
             "Everything FormShot's own engine does works here.")
FOLDERS = "FormShot for Android cannot open a folder or another app's editor; save the file to the device instead."


def on() -> bool:
    return config.android()


def refuse_http(message: str) -> None:
    if on():
        raise HTTPException(status_code=501, detail=message)


def refuse_command(message: str) -> None:
    if on():
        raise CommandError(message, 501)
