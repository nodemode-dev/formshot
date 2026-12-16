import hmac
import json
import os
import secrets
import shutil
import subprocess
import time
import uuid
from pathlib import Path

from app import settings
from app.agent import agent_extra, agent_lookup, claude_code, config, providers, terminal

agent_extra.register(agent_lookup)
CONTRACT = "2.3.1"
NOT_INSTALLED = 424
PROGRAMS = {
    "codex": {"title": "Codex", "override": "CODEX_BIN"},
    "opencode": {"title": "OpenCode", "override": "OPENCODE_BIN"},
    "grok": {"title": "Grok Build", "override": "GROK_BIN"},
    "cursor": {"title": "Cursor", "override": "CURSOR_BIN"},
    "antigravity": {"title": "Antigravity", "override": "ANTIGRAVITY_BIN"},
    "ollama": {"title": "Ollama", "override": "OLLAMA_BIN"},
}
TAB_FILES = {"antigravity": (".agents", "mcp_config.json"), "grok": (".mcp.json",), "opencode": ("opencode.json",)}
OPENCODE_SCHEMA = "https://opencode.ai/config.json"
OLLAMA_WAIT = 15.0
TAB_ENTRY = "formshot_tab"
TOKEN_VAR = "FORMSHOT_TAB_TOKEN"
TOKEN_HEADER = "x-formshot-tab"
CLOSED_REPLY = "This FormShot tab has closed, so its access has ended."
TOKENS: set[str] = set()
_cache: dict = {"at": 0.0, "value": None}


def issue() -> str:
    token = secrets.token_urlsafe(32)
    TOKENS.add(token)
    return token


def revoke(token: str | None) -> None:
    TOKENS.discard(token or "")


def valid(token: str | None) -> bool:
    return isinstance(token, str) and bool(token) and any(hmac.compare_digest(token.encode(), t.encode()) for t in list(TOKENS))


def _write_private(path: Path, text: str) -> None:
    path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    part = path.with_name(path.name + f".part-{os.getpid()}")
    with os.fdopen(os.open(part, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600), "w", encoding="utf-8") as fh:
        fh.write(text)
    os.replace(part, path)


def tab_folder(kind: str, tab: str = "") -> Path:
    folder = config.data_dir() / "agent-tabs" / kind
    if tab:
        folder = folder / tab
    folder.mkdir(parents=True, exist_ok=True)
    return folder


def remove_tab_folder(folder: Path, token: str, kind: str = "antigravity") -> None:
    remove_tab_entry(folder, token, kind)
    shutil.rmtree(folder, ignore_errors=True)


def private_file(kind: str, text: str, stem: str = "mcp", suffix: str = ".json") -> Path:
    path = tab_folder(kind) / f"{stem}-{uuid.uuid4().hex[:12]}{suffix}"
    _write_private(path, text)
    return path


def _env(path: str, token: str) -> dict:
    base = claude_code.child_env()
    return agent_lookup.child_env(path, base=base, front=[str(config.REPO_DIR)] if not config.FROZEN else [],
                                  extra=config.mcp_env() | {TOKEN_VAR: token})


def _setting(kind: str) -> str:
    value = settings.stored().get(agent_lookup.PROGRAMS[kind].get("setting", ""))
    return value if isinstance(value, str) else ""


def _located(kind: str, fresh: bool = False) -> agent_lookup.Found:
    found = agent_lookup.find(kind, setting=_setting(kind), override_vars=config.env_names(PROGRAMS[kind]["override"]), fresh=fresh)
    return agent_lookup.check(found, agent_lookup.child_env(found.path), 15.0, fresh)


def _program(kind: str, fresh: bool) -> dict:
    found = _located(kind, fresh)
    install = agent_lookup.install(kind)
    out = {"installed": found.state == "runs", "version": found.version, "install": "" if found.state == "runs" else install,
           "signedIn": None, "label": PROGRAMS[kind]["title"]}
    if found.state == "broken":
        out["note"] = agent_lookup.sentence(found, install)
    if kind == "ollama":
        entry = ollama_entry()
        out["server"] = entry.get("base_url", "") if entry and providers.answers({**entry, "name": "Ollama"}) else ""
        if out["server"] and not out["installed"]:
            out["note"] = f"An Ollama server answers at {out['server']}. Choose Ollama under Preferences, Agents, Providers to use its models in Chat."
    return out


def ollama_entry() -> dict:
    return providers.find(providers.load()[0], "ollama") or {}


def ollama_words(path: str, env: dict) -> list[str]:
    chosen = ollama_entry().get("model")
    if chosen:
        return [path, "run", chosen]
    try:
        listed = agent_lookup.run([path, "list"], env, OLLAMA_WAIT)
    except (OSError, subprocess.SubprocessError, agent_lookup.CommandLineRefused):
        return [path, "list"]
    rows = [line.split()[0] for line in (listed.stdout or "").splitlines()[1:] if line.strip()]
    return [path, "run", rows[0]] if rows else [path, "list"]


def status(fresh: bool = False) -> dict:
    if fresh or _cache["value"] is None or time.time() - _cache["at"] >= 60:
        _cache.update(at=time.time(), value={kind: _program(kind, fresh) for kind in PROGRAMS})
    claude = claude_code.info(fresh=fresh)
    return {"claude": {"installed": claude["installed"], "version": claude["version"], "signedIn": None,
                       "install": "" if claude["installed"] else agent_lookup.install("claude")}, **_cache["value"], "contract": CONTRACT}


def _installed() -> None:
    agent_lookup.forget()
    _cache["value"] = None
    claude_code._cache["value"] = None


def install_tab(kind: str, cols: int, rows: int) -> dict:
    title = "Claude Code" if kind == "claude" else PROGRAMS[kind]["title"]
    words = agent_lookup.install_argv(kind)
    if not words:
        raise LookupError(f"FormShot has no install command for {title} on this computer")
    named = f"Install {title}"
    running = next((s for s in terminal.SESSIONS.values() if s.kind == "shell" and s.alive and s.title == named), None)
    if running is None:
        running = terminal.open_session(str(Path.home()), cols, rows, named, words, terminal.base_env(), "shell",
                                        banner=f"$ {agent_lookup.install(kind)}\r\n", on_exit=_installed)
    return running.describe() | {"install": agent_lookup.install(kind)}


def _servers(path: Path) -> dict:
    data = json.loads(path.read_text(encoding="utf-8") or "{}") if path.exists() else {}
    if not isinstance(data, dict) or not isinstance(data.get("mcpServers", {}), dict):
        raise OSError(f"{path} is not an MCP servers file FormShot can read, so it was left alone")
    return data


def _entry(env: dict) -> dict:
    command, args = claude_code.launcher()
    return {"command": command, "args": args, "env": env}


def tab_file(folder: Path, kind: str = "antigravity") -> Path:
    return folder.joinpath(*TAB_FILES[kind])


def write_tab_entry(folder: Path, token: str, kind: str = "antigravity") -> None:
    path = tab_file(folder, kind)
    if kind == "opencode":
        command, args = claude_code.launcher()
        entry = {"type": "local", "command": [command, *args], "environment": config.mcp_env() | {TOKEN_VAR: token}, "enabled": True}
        _write_private(path, json.dumps({"$schema": OPENCODE_SCHEMA, "mcp": {TAB_ENTRY: entry}}, indent=2) + "\n")
        return
    data = _servers(path)
    entry = _entry(config.mcp_env() | {TOKEN_VAR: token})
    data.setdefault("mcpServers", {})[TAB_ENTRY] = {"type": "stdio", **entry} if kind == "grok" else entry
    _write_private(path, json.dumps(data, indent=2) + "\n")


def remove_tab_entry(folder: Path, token: str, kind: str = "antigravity") -> None:
    path = tab_file(folder, kind)
    try:
        data = _servers(path)
        entry = data.get("mcpServers", {}).get(TAB_ENTRY)
        if not isinstance(entry, dict) or (entry.get("env") or {}).get(TOKEN_VAR) != token:
            return
        del data["mcpServers"][TAB_ENTRY]
        _write_private(path, json.dumps(data, indent=2) + "\n")
    except (OSError, ValueError):
        return


def cursor_config(folder: Path) -> None:
    path = folder / ".cursor" / "mcp.json"
    entry = _entry({key: "${env:" + key + "}" for key in (*config.mcp_env(), TOKEN_VAR)})
    try:
        data = _servers(path)
    except (OSError, ValueError):
        return
    if data.get("mcpServers", {}).get(TAB_ENTRY) == entry:
        return
    data.setdefault("mcpServers", {})[TAB_ENTRY] = entry
    _write_private(path, json.dumps(data, indent=2) + "\n")


def _toml(value: str | list, literal: bool) -> str:
    if isinstance(value, list):
        return "[" + ",".join(_toml(item, literal) for item in value) + "]" if literal else json.dumps(value)
    return f"'{value}'" if literal and "'" not in value and "\n" not in value else json.dumps(value)


def codex_args(literal: bool = False) -> list[str]:
    command, args = claude_code.launcher()
    if literal:
        command, args = agent_lookup.short_name(command), [agent_lookup.short_name(a) for a in args]
    key = f"mcp_servers.{TAB_ENTRY}"
    return ["-c", f"{key}.command={_toml(command, literal)}", "-c", f"{key}.args={_toml(args, literal)}",
            "-c", f"{key}.env_vars={_toml([*config.mcp_env(), TOKEN_VAR], literal)}", "-c", f"{key}.tool_timeout_sec=1800"]


def start_words(kind: str, path: str) -> list[str]:
    try:
        return agent_lookup.start_argv([path] + (codex_args() if kind == "codex" else []))
    except agent_lookup.CommandLineRefused:
        if kind != "codex" or not agent_lookup.windows():
            raise
    return agent_lookup.start_argv([path] + codex_args(literal=True))


def open_terminal(kind: str, cols: int, rows: int) -> dict:
    if kind not in PROGRAMS:
        raise KeyError(kind)
    found = _located(kind)
    if found.state != "runs":
        found = _located(kind, fresh=True)
    if found.state != "runs":
        raise LookupError(agent_lookup.sentence(found, agent_lookup.install(kind)))
    if kind == "ollama":
        env = agent_lookup.child_env(found.path, base=claude_code.child_env())
        words = agent_lookup.start_argv(ollama_words(found.path, env), env)
        return terminal.open_session(str(claude_code.workdir()), cols, rows, PROGRAMS[kind]["title"], words, env, kind).describe()
    argv = start_words(kind, found.path)
    own = tab_folder(kind, secrets.token_hex(6)) if kind in TAB_FILES else None
    folder = own or claude_code.workdir()
    if kind == "cursor":
        cursor_config(folder)
    token = issue()
    try:
        if own:
            write_tab_entry(own, token, kind)
        session = terminal.open_session(str(folder), cols, rows, PROGRAMS[kind]["title"], argv, _env(found.path, token), kind)
    except BaseException:
        revoke(token)
        if own:
            remove_tab_folder(own, token, kind)
        raise
    session.on_close.append(lambda: revoke(token))
    if own:
        session.on_close.append(lambda: remove_tab_folder(own, token, kind))
    return session.describe()
