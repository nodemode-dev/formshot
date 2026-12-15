"""FormPortal's apps folder and install records, read the way FormPortal itself reads them (CONTRACTS.md C1,
formportal/core/src/portal.rs apps_dir, app_dir and app_base).

FormShot starts no other Form app. It uses this to say, beside each app that can hand work over, whether that app is
installed through FormPortal, wherever the person moved FormPortal's apps folder."""

from __future__ import annotations

import json
import os
import sys
from pathlib import Path

PREFS_FILE = "preferences.json"
STATE_FILE = "installed.json"
CHANNELS = ("stable", "beta", "nightly")


def _home() -> Path:
    return Path(os.environ.get("HOME") or os.environ.get("USERPROFILE") or Path.home())


def portal_root() -> Path:
    env = os.environ.get("FORMPORTAL_ROOT", "").strip()
    if env:
        return Path(env)
    if sys.platform == "darwin":
        support = _home() / "Library" / "Application Support"
        new, old = support / "studio.formai.portal", support / "dev.formai.portal"
        return old if old.is_dir() and not new.exists() else new
    if os.name == "nt":
        base = os.environ.get("LOCALAPPDATA")
        return (Path(base) if base else _home() / "AppData" / "Local") / "FormPortal"
    base = os.environ.get("XDG_DATA_HOME")
    return (Path(base) if base else _home() / ".local" / "share") / "formportal"


def _read(path: Path) -> dict:
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return {}
    return data if isinstance(data, dict) else {}


def _chosen(value: object) -> Path | None:
    return Path(value) if isinstance(value, str) and value.strip() else None


def apps_folder(product: str, root: Path | None = None) -> Path:
    base = root or portal_root()
    prefs = _read(base / PREFS_FILE)
    folders = prefs.get("app_folders")
    own = _chosen(folders.get(product)) if isinstance(folders, dict) else None
    return own or _chosen(prefs.get("apps_folder")) or base / "apps"


def install_path(product: str, channel: str = "stable", root: Path | None = None) -> Path | None:
    state = _read((root or portal_root()) / STATE_FILE)
    for install in state.get("installs") or []:
        if isinstance(install, dict) and install.get("product") == product and install.get("channel") == channel:
            current = install.get("current")
            path = current.get("path") if isinstance(current, dict) else None
            return Path(path) if isinstance(path, str) and path else None
    return None


def is_portal_install(product: str, path: Path, root: Path | None = None) -> bool:
    folder = apps_folder(product, root) / product
    try:
        return path.resolve().is_relative_to(folder.resolve())
    except OSError:
        return path.is_relative_to(folder)


def installed(product: str, root: Path | None = None) -> Path | None:
    for channel in CHANNELS:
        found = install_path(product, channel, root)
        if found is not None and found.exists() and is_portal_install(product, found, root):
            return found
    return None
