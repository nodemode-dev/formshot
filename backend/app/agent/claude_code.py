import json
import os
import secrets
import shlex
import subprocess
import sys
import threading
import time
from pathlib import Path

from app import android
from app.agent import agent_lookup, agent_programs, config, terminal
from app.agent.commands import CommandError, command

KEEP_ENV = {"CLAUDE_CODE_OAUTH_TOKEN", "CLAUDE_CODE_USE_BEDROCK", "CLAUDE_CODE_USE_VERTEX", "CLAUDE_CONFIG_DIR"}
INSTALL = "Claude Code is not installed: install it from https://claude.com/claude-code, run claude once in a terminal to sign in, then open it here again"
NOTE = ("You are Claude Code running in the terminal dock inside FormShot, the 3D product renderer open on this computer. "
        "Work on the scene with the formshot MCP server's tools: start with the scene listing, look at a render before and after a change, "
        "and dress parts with materials, light them and set the camera the way a product photographer would. "
        "They act on the scene open in the window, the person sees every change happen, and each change is one undo step. "
        "Use the formshot-rendering skill when it is available.")
SERVER = "formshot"
BESIDE = ".formshot-tab"
PASTE = ("\x1b[200~", "\x1b[201~")
_cache: dict = {"at": 0.0, "value": None}


def child_env() -> dict:
    return {k: v for k, v in terminal.base_env().items() if not k.startswith("CLAUDE") or k in KEEP_ENV}


def _from_login_shell() -> str | None:
    if os.name == "nt":
        return None
    shell = terminal.login_shell()
    try:
        out = subprocess.run(shell + ["-c", "command -v claude"], capture_output=True, text=True, timeout=10, env=child_env())
    except (OSError, subprocess.SubprocessError):
        return None
    found = out.stdout.strip().splitlines()[-1:] if out.returncode == 0 else []
    return found[0] if found and os.path.isabs(found[0]) else None


def _pref(key: str) -> str:
    value = config.load_prefs().get(key)
    return value.strip() if isinstance(value, str) else ""


def _runnable(path: str) -> bool:
    p = Path(path).expanduser()
    return p.is_file() and os.access(p, os.X_OK)


def cli() -> str | None:
    chosen = _pref("claudeBin")
    if chosen and _runnable(chosen):
        return str(Path(chosen).expanduser())
    found = agent_lookup.find("claude", setting="", override_vars=config.env_names("CLAUDE_BIN"))
    return found.path or _from_login_shell()


def info(fresh: bool = False) -> dict:
    if not fresh and _cache["value"] is not None and time.time() - _cache["at"] < 60:
        return _cache["value"]
    path, version = cli(), None
    if path:
        try:
            out = subprocess.run([path, "--version"], capture_output=True, text=True, timeout=15, env=child_env())
            version = (out.stdout.strip().split() or [None])[0]
        except (OSError, subprocess.SubprocessError):
            path = None
    _cache["value"], _cache["at"] = {"installed": bool(path), "path": path, "version": version}, time.time()
    return _cache["value"]


def launcher() -> tuple[str, list[str]]:
    if config.FROZEN:
        return sys.executable, ["--mcp"]
    if os.name == "nt":
        return sys.executable, ["-I", str(config.REPO_DIR / "mcp" / "server.py")]
    return str(config.REPO_DIR / "formshot"), ["mcp"]


def mcp_config(token: str | None = None) -> str:
    env = config.mcp_env() | ({agent_programs.TOKEN_VAR: token} if token else {})
    command_, args = launcher()
    return json.dumps({"mcpServers": {SERVER: {"type": "stdio", "command": command_, "args": args, "env": env}}})


def workdir() -> Path:
    raw = _pref("claudeFolder") or config.env("AGENT_DIR")
    folder = Path(raw).expanduser() if raw else config.data_dir() / "Agent"
    try:
        folder.mkdir(parents=True, exist_ok=True)
    except OSError as e:
        raise CommandError(f"Claude Code cannot start in {folder}: {e.strerror or e}; choose another folder in Preferences, AI agents", 400) from None
    return folder


def wrap(cmd: list[str]) -> list[str]:
    if os.name == "nt":
        return agent_lookup.start_argv(cmd)
    return terminal.login_shell() + ["-c", "exec " + shlex.join(cmd)]


def argv(path: str, prompt: str | None, resume: str | None = None, config_file: str | None = None, note: str | None = None) -> list[str]:
    cmd = [path, "--mcp-config", config_file or mcp_config(), "--allowedTools", f"mcp__{SERVER}"]
    cmd += ["--append-system-prompt-file", note] if note else ["--append-system-prompt", NOTE]
    if resume:
        cmd += ["--resume", resume]
    if prompt:
        cmd.append(prompt)
    return wrap(cmd)


def spaced(word: str) -> bool:
    return any(c in word for c in " \t")


def beside(folder: Path, made: list[Path], *paths: str) -> list[str]:
    out = []
    for path in paths:
        source = Path(path) if Path(path).is_absolute() else folder / path
        copy = folder / BESIDE / f"{secrets.token_hex(8)}{source.suffix}"
        agent_programs._write_private(copy, source.read_text(encoding="utf-8"))
        made.append(copy)
        out.append(os.path.join(BESIDE, copy.name))
    return out


def windows_words(path: str, mcp_file: str, folder: Path, made: list[Path], text: str = NOTE) -> tuple[str, str, str]:
    note = agent_programs.private_file("claude", text, "note", ".txt")
    made.append(note)
    path, mcp_file, shown = (agent_lookup.short_name(p) for p in (path, mcp_file, str(note)))
    if spaced(mcp_file) or spaced(shown):
        mcp_file, shown = beside(folder, made, mcp_file, shown)
    return path, mcp_file, shown


def launch(path: str, prompt: str | None, resume: str | None, mcp_file: str, folder: Path, made: list[Path]) -> tuple[list[str], str | None]:
    try:
        return argv(path, prompt, resume, mcp_file), None
    except agent_lookup.CommandLineRefused:
        if not agent_lookup.windows():
            raise
    path, mcp_file, note = windows_words(path, mcp_file, folder, made)
    try:
        return argv(path, prompt, resume, mcp_file, note), None
    except agent_lookup.CommandLineRefused:
        if not prompt:
            raise
    return argv(path, None, resume, mcp_file, note), prompt


def forget(made: list[Path]) -> None:
    for gone in made:
        try:
            gone.unlink(missing_ok=True)
            if gone.parent.name == BESIDE:
                gone.parent.rmdir()
        except OSError:
            continue


def type_when_ready(session: terminal.Session, text: str, limit: float = 45.0) -> None:
    def wait() -> None:
        started, seen, still = time.time(), "", 0.0
        while session.alive and time.time() - started < limit:
            time.sleep(0.3)
            now = session.scrollback()[-2000:]
            still = still + 0.3 if now and now == seen else 0.0
            seen = now
            if still >= 1.5:
                terminal.write(session.id, PASTE[0] + text + PASTE[1] + "\r")
                return
    threading.Thread(target=wait, name=f"first-message-{session.id}", daemon=True).start()


@command("claudecode.status", "Claude Code", mutates=False,
         description="Whether the Claude Code CLI is installed (its path and version), the folder it starts in, and the terminal tab it runs in when open.")
def status() -> dict:
    tab = next((s.describe() for s in terminal.SESSIONS.values() if s.kind == "claude"), None)
    chosen = _pref("claudeBin")
    note = f"{chosen} is not a program FormShot can run, so it uses the one found on this computer" if chosen and not _runnable(chosen) else ""
    return info(fresh=True) | {"folder": str(workdir()), "terminal": tab, "binNote": note, "firstMessage": _pref("claudeFirstMessage")}


@command("claudecode.open", "Open Claude Code", {"prompt": {"type": "string", "description": "a first message to start the session with"},
                                                  "cols": {"type": "integer"}, "rows": {"type": "integer"}, "fresh": {"type": "boolean"},
                                                  "resume": {"type": "string", "description": "a Claude Code session id to continue, such as the Chat tab's"}}, mutates=False,
         description="Starts the person's own Claude Code sign-in in a terminal tab of FormShot's dock, connected to FormShot's MCP tools. Reuses the running tab unless fresh is true or resume names a conversation to continue. The window only.")
def open_(prompt: str | None = None, cols: int | None = None, rows: int | None = None, fresh: bool | None = None, resume: str | None = None) -> dict:
    android.refuse_command(android.TERMINAL)
    running = next((s for s in terminal.SESSIONS.values() if s.kind == "claude" and s.alive), None)
    if running is not None and not fresh and not resume:
        if prompt:
            terminal.write(running.id, prompt + "\r")
        return running.describe()
    found = info(fresh=True)
    if not found["installed"]:
        raise CommandError(INSTALL, agent_programs.NOT_INSTALLED)
    prompt = prompt or _pref("claudeFirstMessage") or None
    token = agent_programs.issue()
    made = [agent_programs.private_file("claude", mcp_config(token))]
    try:
        folder = workdir()
        cmd, later = launch(found["path"], prompt, resume, str(made[0]), folder, made)
        session = terminal.open_session(str(folder), cols or 100, rows or 30, "Claude Code (from Chat)" if resume else "Claude Code",
                                        cmd, child_env(), "claude")
    except BaseException as exc:
        agent_programs.revoke(token)
        forget(made)
        if isinstance(exc, (ValueError, agent_lookup.CommandLineRefused)):
            raise CommandError(str(exc), 400) from None
        raise
    session.on_close.append(lambda: agent_programs.revoke(token))
    session.on_close.append(lambda: forget(made))
    if later:
        type_when_ready(session, later)
    return session.describe()
