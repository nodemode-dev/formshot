"""The Python client's command reference, kept in step by ./formshot agents sync (0.13.0)."""

import json
import keyword
from pathlib import Path

TARGET = Path("python") / "formshot" / "commands.md"


def ident(part: str) -> str:
    return part + "_" if keyword.iskeyword(part) else part


def kind(prop: dict) -> str:
    if "const" in prop:
        return json.dumps(prop["const"])
    if "enum" in prop:
        return " | ".join(json.dumps(v) for v in prop["enum"])
    for many in ("anyOf", "oneOf"):
        if isinstance(prop.get(many), list):
            return " or ".join(dict.fromkeys(kind(p) for p in prop[many] if isinstance(p, dict)))
    value = prop.get("type", "value")
    if isinstance(value, list):
        return " or ".join(str(v) for v in value)
    if value == "array" and isinstance(prop.get("items"), dict):
        return f"array of {kind(prop['items'])}"
    return str(value)


def argument(name: str, prop: dict, required: set) -> str:
    prop = prop if isinstance(prop, dict) else {}
    parts = [f"- `{ident(name)}`: {kind(prop)}"]
    if name in required:
        parts.append(", required")
    if "default" in prop:
        parts.append(f", default `{json.dumps(prop['default'])}`")
    lo = prop.get("minimum", prop.get("exclusiveMinimum"))
    hi = prop.get("maximum", prop.get("exclusiveMaximum"))
    if lo is not None or hi is not None:
        parts.append(f", from {lo if lo is not None else '-inf'} to {hi if hi is not None else 'inf'}")
    text = " ".join(str(prop.get("description") or "").split())
    if text:
        parts.append(f". {text}")
    if prop.get("type") == "object" and isinstance(prop.get("properties"), dict):
        parts.append(f" (fields {', '.join(prop['properties'])})")
    return "".join(parts)


def call(name: str, schema: dict) -> str:
    props = schema.get("properties") or {}
    required = set(schema.get("required") or [])
    names = [f"{ident(k)}=..." for k in props if k in required]
    if len(names) < len(props):
        names.append("...")
    return f"fs.{'.'.join(ident(p) for p in name.split('.'))}({', '.join(names)})"


def render(cat: dict) -> str:
    commands = cat.get("commands") or []
    groups: dict[str, list[dict]] = {}
    for c in commands:
        groups.setdefault(c["name"].split(".", 1)[0] if "." in c["name"] else "(top level)", []).append(c)
    lines = [
        "# FormShot commands from Python",
        "",
        f"Generated from the engine's command catalogue (FormShot {cat.get('version', '')}, {len(commands)} commands) by `./formshot agents sync`; do not edit by hand.",
        "",
        "Every command is a method of the client: `fs = formshot.connect()`, then `fs.group.command(argument=value)`, or `fs.call(\"group.command\", {...})`. "
        "Arguments are keywords; an argument named like a Python keyword takes a trailing underscore (`from_=`, `as_=`), and so does a group (`fs.import_.probe()`). "
        "A failing command raises `formshot.CommandError` with the engine's `code` and `message`. `help(fs.group.command)` shows the same text as below.",
        "",
        "## Contents",
        "",
    ]
    for g, cmds in groups.items():
        lines.append(f"- {g}: " + ", ".join(f"`{c['name']}`" for c in cmds))
    lines.append("")
    for g, cmds in groups.items():
        lines += [f"## {g}", ""]
        for c in cmds:
            schema = c.get("inputSchema") or c.get("args") or {}
            schema = schema if isinstance(schema, dict) else {}
            lines += [f"### {c['name']}", "", f"`{call(c['name'], schema)}`", ""]
            text = " ".join(str(c.get("description") or "").split())
            if c.get("alias_of"):
                text = (text + " " if text else "") + f"Another name for `{c['alias_of']}`."
            if text:
                lines += [text, ""]
            props = schema.get("properties") or {}
            required = set(schema.get("required") or [])
            lines += [argument(k, v, required) for k, v in props.items()] if props else ["- no arguments"]
            hints = c.get("annotations") or {}
            notes = []
            if hints.get("readOnlyHint"):
                notes.append("reads only")
            elif c.get("mutates") is not False and not hints.get("destructiveHint"):
                notes.append("changes the document (undoable)")
            if hints.get("destructiveHint"):
                notes.append("destructive: writes or removes files, replaces the document or cancels render work, which undo cannot take back")
            if notes:
                lines += ["", "Note: " + "; ".join(notes) + "."]
            lines.append("")
    return "\n".join(lines).rstrip() + "\n"


def sync(root: Path, cat: dict, check: bool) -> bool:
    path = root / TARGET
    text = render(cat)
    current = path.read_text(encoding="utf-8") if path.is_file() else None
    drift = current != text
    if check:
        print(f"[formshot] {TARGET.as_posix()} has drifted from the engine's commands; run ./formshot agents sync" if drift
              else f"[formshot] {TARGET.as_posix()} up to date")
        return drift
    if drift:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_text(text, encoding="utf-8", newline="\n")
        print(f"[formshot] wrote {TARGET.as_posix()} ({len(cat.get('commands') or [])} commands)")
    return False
