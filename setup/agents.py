#!/usr/bin/env python3
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))

import agents_guide  # noqa: E402
import agents_python  # noqa: E402

EXTRAS = (agents_guide, agents_python)
SKILL_NAME = "formshot-rendering"
SKILL = ROOT / ".claude" / "skills" / SKILL_NAME
MIRROR = ROOT / ".agents" / "skills" / SKILL_NAME
REFERENCE = SKILL / "references" / "tools.md"
LAUNCHER = "formshot"
LAUNCH = str(ROOT / LAUNCHER)
ARGS = ["mcp"]
MANIFEST = ROOT / "agents" / "manifest.json"
DOCK = {"present": True, "positions": ["bottom"], "tabs": ["chat", "terminal", "claude-code", "codex", "opencode", "grok", "cursor", "antigravity", "ollama"]}
DOCK_DIR = ROOT / "frontend" / "src" / "dock"
DOCK_VERSION = "2.3.1"
ENGINE = ROOT / "native" / "target" / "release" / ("formshot-engine.exe" if os.name == "nt" else "formshot-engine")
GROUP_TITLES = {
    "system": "Engine",
    "scene": "Scene",
    "node": "Nodes",
    "material": "Materials",
    "light": "Lighting",
    "camera": "Cameras",
    "environment": "Environment",
    "render": "Rendering",
    "view": "Viewing",
    "file": "Files",
    "history": "History",
}


def say(text: str) -> None:
    print(f"[formshot] {text}")


def catalogue() -> dict:
    if ENGINE.exists():
        out = subprocess.run([str(ENGINE), "catalogue"], check=True, capture_output=True, text=True).stdout
    else:
        out = subprocess.run(["cargo", "run", "-q", "--release", "-p", "fsh-cli", "--", "catalogue"], cwd=ROOT / "native",
                             check=True, capture_output=True, text=True).stdout
    data = json.loads(out)
    if isinstance(data, list):
        data = {"commands": data}
    data.setdefault("version", (ROOT / "VERSION").read_text(encoding="utf-8").strip())
    for c in data.get("commands", []):
        c.setdefault("group", c["name"].split(".", 1)[0] if "." in c["name"] else "system")
        c.setdefault("description", "")
        c.setdefault("inputSchema", c.get("input_schema") or c.get("args") or {})
        c.setdefault("annotations", {})
    return data


def describe(name: str, spec: dict, required: set) -> str:
    kind = spec.get("type", "value")
    if kind == "array" and isinstance(spec.get("items"), dict):
        kind = f"array of {spec['items'].get('type', 'value')}"
    parts = [f"- `{name}`: {kind}"]
    if "enum" in spec:
        parts.append(" (" + " | ".join(str(v) for v in spec["enum"]) + ")")
    if name in required:
        parts.append("; required")
    if "default" in spec:
        parts.append(f"; default {json.dumps(spec['default'])}")
    for lo, hi in (("minimum", "maximum"), ("exclusiveMinimum", "maximum")):
        if lo in spec or hi in spec:
            parts.append(f"; range {spec.get(lo, '-inf')} to {spec.get(hi, 'inf')}")
            break
    if spec.get("description"):
        parts.append(f"; {spec['description']}")
    if spec.get("type") == "object" and isinstance(spec.get("properties"), dict):
        parts.append("; fields " + ", ".join(spec["properties"].keys()))
    return "".join(parts)


def render(cat: dict) -> str:
    lines = [
        "# formshot tools",
        "",
        f"Generated from the engine's command catalogue (formshot {cat['version']}) by `./formshot agents sync`; do not edit by hand.",
        "",
        "## Contents",
        "",
    ]
    groups: dict[str, list[dict]] = {}
    for c in cat["commands"]:
        groups.setdefault(c["group"], []).append(c)
    for g, cmds in groups.items():
        lines.append(f"- {GROUP_TITLES.get(g, g.title())}: " + ", ".join(f"`{c['name']}`" for c in cmds))
    lines.append("")
    for c in cat["commands"]:
        lines += [f"## {c['name']}", "", c["description"], ""]
        schema = c["inputSchema"] if isinstance(c["inputSchema"], dict) else {}
        props = schema.get("properties") or {}
        required = set(schema.get("required") or [])
        if props:
            lines += [describe(k, v, required) for k, v in props.items()]
        else:
            lines.append("- no parameters")
        hints = c["annotations"]
        notes = []
        if hints.get("readOnlyHint"):
            notes.append("read-only")
        if hints.get("destructiveHint"):
            notes.append("destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back")
        if hints.get("idempotentHint") and not hints.get("readOnlyHint"):
            notes.append("safe to repeat")
        if c.get("keys"):
            notes.append("in the window: " + ", ".join(c["keys"]))
        if notes:
            lines += ["", "Note: " + "; ".join(notes) + "."]
        lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def skill_list() -> list[dict]:
    base = ROOT / ".claude" / "skills"
    if not base.is_dir():
        return []
    found = []
    for skill in sorted(d for d in base.iterdir() if d.is_dir()):
        inner = skill / "sub-skills"
        subs = sorted(d.name for d in inner.iterdir() if (d / "SUB-SKILL.md").is_file()) if inner.is_dir() else []
        found.append({"name": skill.name, "sub_skills": subs})
    return found


def launch() -> dict:
    bins = json.loads((ROOT / "src-tauri" / "tauri.conf.json").read_text(encoding="utf-8"))["bundle"]["externalBin"]
    entry = (ROOT / "backend" / "formshot_engine.py").read_text(encoding="utf-8")
    engine = next((Path(b).name for b in bins if Path(b).name.endswith("-engine-backend")), None)
    if engine is None or 'engine_start.prepare(["--mcp"])' not in entry:
        raise SystemExit("[formshot] the bundled service does not answer run mcp")
    return {"binary": engine, "args": ["run", "mcp"]}


def manifest_text(cat: dict) -> str:
    names = [c["name"] for c in cat["commands"]]
    read_only = [c["name"] for c in cat["commands"] if (c.get("annotations") or {}).get("readOnlyHint") is True]
    router = ROOT / "backend" / "app" / "routers" / "mcp.py"
    http = router.is_file() and '@router.post("/mcp")' in router.read_text(encoding="utf-8")
    transports = (["stdio"] if (ROOT / "setup" / "mcp_stdio.py").is_file() and http else []) + (["http"] if http else [])
    data = {
        "format": "form-agent-manifest",
        "version": 1,
        "app": LAUNCHER,
        "mcp": {"tools": names, "read_only": read_only, "approval_gated": [n for n in names if n not in read_only], "transports": transports, "launch": launch()},
        "skills": skill_list(),
        "dock": DOCK if DOCK_DIR.is_dir() else None,
        "extensions": None,
    }
    return json.dumps(data, indent=2, ensure_ascii=False) + "\n"


def files_under(base: Path) -> dict:
    return {p.relative_to(base).as_posix(): p for p in sorted(base.rglob("*")) if p.is_file() and "__pycache__" not in p.parts and p.name != ".DS_Store"} if base.is_dir() else {}


def sync(check: bool) -> int:
    cat = catalogue()
    extra = [part.sync(ROOT, cat, check) for part in EXTRAS]
    manifest = manifest_text(cat)
    stale = not MANIFEST.exists() or MANIFEST.read_text(encoding="utf-8") != manifest
    if not SKILL.is_dir():
        say(f"the rendering skill (.claude/skills/{SKILL_NAME}) is not there yet; no tool reference to write or mirror")
        drift = False
        text = ""
    else:
        text = render(cat)
        current = REFERENCE.read_text(encoding="utf-8") if REFERENCE.exists() else ""
        mirrored = (MIRROR / "references" / "tools.md").read_text(encoding="utf-8") if (MIRROR / "references" / "tools.md").exists() else ""
        drift = current != text or mirrored != text
    if check:
        if SKILL.is_dir():
            say("the rendering skill's tool reference has drifted; run ./formshot agents sync" if drift else "tool reference up to date")
        if stale:
            say("agents/manifest.json is not what the engine's commands and the skills folder say; run ./formshot agents sync")
        return 1 if drift or stale or any(extra) else 0
    wrote = []
    if SKILL.is_dir():
        REFERENCE.parent.mkdir(parents=True, exist_ok=True)
        REFERENCE.write_text(text, encoding="utf-8")
        if MIRROR.exists():
            shutil.rmtree(MIRROR)
        shutil.copytree(SKILL, MIRROR)
        wrote += [str(REFERENCE.relative_to(ROOT)), f"the mirror {MIRROR.relative_to(ROOT)}"]
    MANIFEST.parent.mkdir(parents=True, exist_ok=True)
    MANIFEST.write_text(manifest, encoding="utf-8", newline="\n")
    wrote.append(str(MANIFEST.relative_to(ROOT)))
    say(f"wrote {', '.join(wrote)} ({len(cat['commands'])} commands)")
    return 0


def check_server(rel: str, server, problems: list[str]) -> None:
    if not isinstance(server, dict):
        problems.append(f"{rel} has no {LAUNCHER} server")
        return
    command, args = server.get("command"), server.get("args") or []
    joined = " ".join(str(a) for a in args)
    if command == "sh":
        if LAUNCHER not in joined or not joined.rstrip().endswith("mcp"):
            problems.append(f"{rel} must run the {LAUNCHER} launcher with mcp")
    elif not isinstance(command, str) or os.path.basename(command) != LAUNCHER or args != ARGS:
        problems.append(f"{rel} must name the {LAUNCHER} launcher with the argument mcp")


def check() -> int:
    problems: list[str] = []
    missing: list[str] = []
    if sync(True):
        problems.append("the tool reference, its mirror or agents/manifest.json is out of date")
    if SKILL.is_dir():
        source, mirror = files_under(SKILL), files_under(MIRROR)
        for rel in sorted(set(source) | set(mirror)):
            if rel not in mirror or rel not in source or source[rel].read_bytes() != mirror[rel].read_bytes():
                problems.append(f".agents/skills/{SKILL_NAME}/{rel} does not match .claude/skills; run ./formshot agents sync")
    else:
        missing.append(f".claude/skills/{SKILL_NAME}")
    for skill in sorted((ROOT / ".claude" / "skills").iterdir()) if (ROOT / ".claude" / "skills").is_dir() else []:
        text = (skill / "SKILL.md").read_text(encoding="utf-8") if (skill / "SKILL.md").is_file() else ""
        name = re.search(r"(?m)^name:\s*(\S+)", text)
        if not name or name.group(1) != skill.name:
            problems.append(f".claude/skills/{skill.name}/SKILL.md has no name matching its folder")
        if not re.search(r"(?m)^description:\s*\S", text):
            problems.append(f".claude/skills/{skill.name}/SKILL.md has no description")
    configs = ((".mcp.json", "json", "mcpServers"), (".cursor/mcp.json", "json", "mcpServers"), (".codex/config.toml", "toml", "mcp_servers"))
    for rel, kind, key in configs:
        path = ROOT / rel
        if not path.is_file():
            missing.append(rel)
            continue
        try:
            text = path.read_text(encoding="utf-8")
            data = json.loads(text) if kind == "json" else tomllib.loads(text)
            check_server(rel, data.get(key, {}).get(LAUNCHER), problems)
        except ValueError as exc:
            problems.append(f"{rel} cannot be read: {exc}")
    if DOCK_DIR.is_dir():
        try:
            held = json.loads((DOCK_DIR / "MANIFEST.json").read_text(encoding="utf-8"))
            kept = held.get("files", {})
            if held.get("version") != DOCK_VERSION:
                problems.append(f"frontend/src/dock/MANIFEST.json says version {held.get('version')}, this app expects {DOCK_VERSION}")
        except (OSError, ValueError):
            kept = {}
            problems.append("frontend/src/dock/MANIFEST.json is missing or not JSON")
        now = {n: hashlib.sha256(p.read_bytes()).hexdigest() for n, p in files_under(DOCK_DIR).items() if n != "MANIFEST.json"}
        for name in sorted(set(kept) | set(now)):
            if kept.get(name) != now.get(name):
                problems.append(f"frontend/src/dock/{name} does not match MANIFEST.json (the shared dock module changes only as a whole new version, copied from FormVis)")
    else:
        missing.append("frontend/src/dock")
    for rel in missing:
        say(f"not there yet: {rel}")
    for line in problems:
        print(f"[formshot] {line}", file=sys.stderr)
    if problems:
        print(f"[formshot] {len(problems)} problem(s)", file=sys.stderr)
        return 1
    say("clean: what is there matches (mirror, skill names, project MCP configs, agents/manifest.json, dock hashes)")
    return 0


def ours(entry) -> bool:
    return isinstance(entry, dict) and entry.get("args") == ARGS and Path(str(entry.get("command", ""))).name == LAUNCHER


def write_json(cfg: Path, data: dict) -> None:
    cfg.parent.mkdir(parents=True, exist_ok=True)
    if cfg.exists():
        shutil.copy2(cfg, cfg.with_name(cfg.name + ".bak"))
    part = cfg.with_name(cfg.name + f".part-{os.getpid()}")
    part.write_text(json.dumps(data, indent=2) + "\n", encoding="utf-8")
    os.replace(part, cfg)


def install_json(title: str, cfg: Path, dry: bool) -> None:
    try:
        data = json.loads(cfg.read_text(encoding="utf-8") or "{}") if cfg.exists() else {}
    except ValueError:
        data = None
    if not isinstance(data, dict) or not isinstance(data.get("mcpServers", {}), dict):
        say(f"{title}: {cfg} is not an MCP servers file formshot can read; left alone")
        return
    entry = {"command": LAUNCH, "args": ARGS}
    have = data.get("mcpServers", {}).get(LAUNCHER)
    if have == entry:
        say(f"{title}: {cfg} already has formshot")
    elif have is not None and not ours(have):
        say(f"{title}: {cfg} has a server named formshot that formshot did not write; left alone")
    else:
        say(f"{title}: " + ("would write" if dry else "writing") + f" formshot into {cfg}")
        if not dry:
            data.setdefault("mcpServers", {})[LAUNCHER] = entry
            write_json(cfg, data)


def grok_spans(lines: list[str]) -> list[tuple[int, int]]:
    heads = [(i, m.group(1)) for i, line in enumerate(lines) if (m := re.match(r"[ \t]*\[\[?([^\[\]\r\n]+)\]\]?[ \t]*(?:#.*)?\r?\n?$", line))]
    spans = []
    for k, (i, header) in enumerate(heads):
        if [p.strip().strip("\"'") for p in header.split(".")][:2] == ["mcp_servers", LAUNCHER]:
            spans.append((i, heads[k + 1][0] if k + 1 < len(heads) else len(lines)))
    return spans


def install_grok(dry: bool) -> None:
    cfg = (Path(os.environ["GROK_HOME"]) if os.environ.get("GROK_HOME") else Path.home() / ".grok") / "config.toml"
    try:
        text = cfg.read_text(encoding="utf-8") if cfg.exists() else ""
        data = tomllib.loads(text)
    except (OSError, UnicodeDecodeError, tomllib.TOMLDecodeError):
        data = None
    if data is None or not isinstance(data.get("mcp_servers", {}), dict):
        say(f"Grok Build: {cfg} is not a settings file formshot can read; left alone")
        return
    entry = {"command": LAUNCH, "args": ARGS, "enabled": True}
    have = data.get("mcp_servers", {}).get(LAUNCHER)
    if have == entry:
        say(f"Grok Build: {cfg} already has formshot")
        return
    if have is not None and not ours(have):
        say(f"Grok Build: {cfg} has a server named formshot that formshot did not write; left alone")
        return
    block = f"[mcp_servers.{LAUNCHER}]\ncommand = {json.dumps(LAUNCH)}\nargs = {json.dumps(ARGS)}\nenabled = true\n"
    lines = text.splitlines(keepends=True)
    spans = grok_spans(lines)
    if spans:
        kept = [line for i, line in enumerate(lines) if not any(a <= i < b for a, b in spans)]
        at = spans[0][0]
        tail = "".join(kept[at:])
        new = "".join(kept[:at]) + block + ("\n" + tail if tail.strip() else "")
    else:
        new = (text.rstrip("\n") + "\n\n" if text.strip() else "") + block
    want = {**data, "mcp_servers": {**data.get("mcp_servers", {}), LAUNCHER: entry}}
    try:
        same = tomllib.loads(new) == want
    except tomllib.TOMLDecodeError:
        same = False
    if not same:
        say(f"Grok Build: {cfg} keeps formshot's server in a form formshot cannot replace on its own; left alone")
        return
    say("Grok Build: " + ("would write" if dry else "writing") + f" formshot into {cfg}")
    if not dry:
        cfg.parent.mkdir(parents=True, exist_ok=True)
        if cfg.exists():
            shutil.copy2(cfg, cfg.with_name(cfg.name + ".bak"))
        part = cfg.with_name(cfg.name + f".part-{os.getpid()}")
        part.write_text(new, encoding="utf-8")
        os.replace(part, cfg)


def install_opencode(dry: bool) -> None:
    base = Path(os.environ["XDG_CONFIG_HOME"]) if os.environ.get("XDG_CONFIG_HOME") else Path.home() / ".config"
    cfg = base / "opencode" / "opencode.json"
    try:
        data = json.loads(cfg.read_text(encoding="utf-8") or "{}") if cfg.exists() else {}
    except (OSError, ValueError):
        data = None
    if not isinstance(data, dict) or not isinstance(data.get("mcp", {}), dict):
        say(f"OpenCode: {cfg} is not a settings file formshot can read; left alone")
        return
    entry = {"type": "local", "command": [LAUNCH, *ARGS], "enabled": True}
    have = data.get("mcp", {}).get(LAUNCHER)
    if have == entry:
        say(f"OpenCode: {cfg} already has formshot")
    elif have is not None and not (isinstance(have, dict) and have.get("command") == entry["command"]):
        say(f"OpenCode: {cfg} has a server named formshot that formshot did not write; left alone")
    else:
        say("OpenCode: " + ("would write" if dry else "writing") + f" formshot into {cfg}")
        if not dry:
            data.setdefault("$schema", "https://opencode.ai/config.json")
            data.setdefault("mcp", {})[LAUNCHER] = entry
            write_json(cfg, data)


def install(dry: bool, targets: list[str]) -> int:
    command = LAUNCH
    targets = targets or ["claude", "codex", "opencode", "cursor", "antigravity", "grok"]
    say("the FormShot service has no MCP tools yet (agents phase, P18); the launcher is registered so it works once they land")
    if "claude" in targets:
        claude = os.environ.get("FSH_CLAUDE_BIN") or shutil.which("claude")
        if claude:
            have = subprocess.run([claude, "mcp", "get", "formshot"], capture_output=True, text=True, timeout=60)
            mine = have.returncode == 0 and "Scope: User" in have.stdout
            if mine and command in have.stdout:
                say("Claude Code: formshot is already registered (user scope)")
            elif mine:
                say("Claude Code: a server named formshot that formshot did not write is registered; left alone")
            else:
                args = [claude, "mcp", "add", "--scope", "user", "formshot", "--", command, "mcp"]
                say(("would run: " if dry else "running: ") + " ".join(args))
                if not dry:
                    subprocess.run(args, timeout=60)
            if SKILL.is_dir():
                skills = Path.home() / ".claude" / "skills" / SKILL_NAME
                same = {k: v.read_bytes() for k, v in files_under(skills).items()} == {k: v.read_bytes() for k, v in files_under(SKILL).items()}
                say(f"the rendering skill is already at {skills}" if same else ("would copy" if dry else "copying") + f" the rendering skill to {skills}")
                if not dry and not same:
                    if skills.exists():
                        shutil.rmtree(skills)
                    shutil.copytree(SKILL, skills)
            else:
                say(f"the rendering skill (.claude/skills/{SKILL_NAME}) is not there yet; nothing to copy")
        else:
            say("Claude Code's claude command was not found; the project's .mcp.json still works inside this folder")
    if "codex" in targets:
        cfg = Path.home() / ".codex" / "config.toml"
        block = f'\n[mcp_servers.formshot]\ncommand = "{command}"\nargs = ["mcp"]\nstartup_timeout_sec = 90\ntool_timeout_sec = 600\n'
        existing = cfg.read_text(encoding="utf-8") if cfg.exists() else ""
        if "[mcp_servers.formshot]" in existing:
            say(f"{cfg} already has formshot")
        else:
            say(("would append" if dry else "appending") + f" formshot to {cfg}")
            if not dry:
                cfg.parent.mkdir(parents=True, exist_ok=True)
                if cfg.exists():
                    shutil.copy2(cfg, cfg.with_suffix(".toml.bak"))
                cfg.write_text(existing + block, encoding="utf-8")
    if "opencode" in targets:
        install_opencode(dry)
    if "cursor" in targets:
        install_json("Cursor", Path.home() / ".cursor" / "mcp.json", dry)
    if "antigravity" in targets:
        install_json("Antigravity", Path.home() / ".gemini" / "config" / "mcp_config.json", dry)
    if "grok" in targets:
        install_grok(dry)
    return 0


def main(argv: list[str]) -> int:
    if not argv or argv[0] not in ("sync", "check", "install"):
        print("usage: ./formshot agents sync [--check] | check | install [--dry-run] [claude|codex|opencode|cursor|antigravity|grok ...]")
        return 2
    if argv[0] == "check":
        return check()
    if argv[0] == "sync":
        return sync("--check" in argv[1:])
    rest = [a for a in argv[1:] if a != "--dry-run"]
    return install("--dry-run" in argv[1:], rest)


if __name__ == "__main__":
    os.chdir(ROOT)
    sys.exit(main(sys.argv[1:]))
