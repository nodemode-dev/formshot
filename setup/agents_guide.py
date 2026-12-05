"""The agent guide's pages in the rendering skill, kept in step by ./formshot agents sync (0.13.0)."""

import json
import re
from pathlib import Path

PAGES = Path("native") / "crates" / "fsh-commands" / "src" / "ext" / "guide"
TARGET = Path(".claude") / "skills" / "formshot-rendering" / "references" / "guide"
KINDS = {
    "object": lambda v: isinstance(v, dict),
    "array": lambda v: isinstance(v, list),
    "string": lambda v: isinstance(v, str),
    "integer": lambda v: isinstance(v, int) and not isinstance(v, bool),
    "number": lambda v: isinstance(v, (int, float)) and not isinstance(v, bool),
    "boolean": lambda v: isinstance(v, bool),
    "null": lambda v: v is None,
}


def say(text: str) -> None:
    print(f"[formshot] {text}")


def examples(text: str) -> list[tuple[int, str]]:
    found, fence = [], None
    for number, line in enumerate(text.splitlines(), 1):
        t = line.strip()
        if t.startswith("```"):
            fence = None if fence is not None else t[3:].strip() == "json"
            continue
        if fence and t:
            found.append((number, t))
    return found


def errors(value, schema: dict, at: str) -> list[str]:
    if not isinstance(schema, dict):
        return []
    out = []
    kinds = schema.get("type")
    if kinds is not None:
        kinds = kinds if isinstance(kinds, list) else [kinds]
        if not any(KINDS.get(k, lambda v: True)(value) for k in kinds):
            return [f"{at} is {json.dumps(value)[:40]}, not {' or '.join(kinds)}"]
    if "const" in schema and value != schema["const"]:
        out.append(f"{at} must be {json.dumps(schema['const'])}")
    if "enum" in schema and value not in schema["enum"]:
        out.append(f"{at} is {json.dumps(value)[:40]}, not one of {', '.join(json.dumps(e) for e in schema['enum'])}")
    for key, test, word in (("minimum", lambda v, m: v >= m, "at least"), ("maximum", lambda v, m: v <= m, "at most"),
                            ("exclusiveMinimum", lambda v, m: v > m, "above")):
        if key in schema and KINDS["number"](value) and not test(value, schema[key]):
            out.append(f"{at} must be {word} {schema[key]}")
    if isinstance(value, str):
        if len(value) < schema.get("minLength", 0) or len(value) > schema.get("maxLength", len(value)):
            out.append(f"{at} has the wrong length")
        if "pattern" in schema and not re.search(schema["pattern"], value):
            out.append(f"{at} does not match {schema['pattern']}")
    if isinstance(value, list):
        if len(value) < schema.get("minItems", 0) or len(value) > schema.get("maxItems", len(value)):
            out.append(f"{at} has {len(value)} items")
        if schema.get("uniqueItems") and len({json.dumps(v, sort_keys=True) for v in value}) != len(value):
            out.append(f"{at} repeats an item")
        prefix = schema.get("prefixItems") or []
        for i, item in enumerate(value):
            out += errors(item, prefix[i] if i < len(prefix) else schema.get("items"), f"{at}[{i}]")
    if isinstance(value, dict):
        props = schema.get("properties") or {}
        out += [f"{at} lacks {k}" for k in schema.get("required") or [] if k not in value]
        extra = schema.get("additionalProperties", True)
        for k, v in value.items():
            if k in props:
                out += errors(v, props[k], f"{at}.{k}")
            elif extra is False:
                out.append(f"{at} has the unknown field {k} (it takes {', '.join(props) or 'nothing'})")
            else:
                out += errors(v, extra, f"{at}.{k}")
            if "propertyNames" in schema:
                out += errors(k, schema["propertyNames"], f"{at} key {k}")
    for key in ("anyOf", "oneOf"):
        if key in schema:
            fits = sum(1 for s in schema[key] if not errors(value, s, at))
            if fits == 0 or (key == "oneOf" and fits > 1):
                out.append(f"{at} fits {fits} of the {key} forms")
    return out


def validate(pages: dict[str, str], cat: dict) -> list[str]:
    commands = {c["name"]: c for c in cat.get("commands", [])}
    problems = []
    guide = commands.get("help.guide")
    if guide is None:
        problems.append("the engine's catalogue has no help.guide; rebuild the engine (./formshot engine build)")
    else:
        listed = set((guide.get("inputSchema") or {}).get("properties", {}).get("page", {}).get("enum") or [])
        problems += [f"guide page {p} is not in help.guide's page list (ext/guide.rs PAGES)" for p in sorted(set(pages) - listed)]
        problems += [f"help.guide lists the page {p}, which has no file" for p in sorted(listed - set(pages))]
    for page, text in pages.items():
        for number, line in examples(text):
            where = f"guide/{page}.md:{number}"
            try:
                ex = json.loads(line)
            except ValueError as exc:
                problems.append(f"{where}: not JSON ({exc})")
                continue
            if not isinstance(ex, dict) or not isinstance(ex.get("name"), str) or set(ex) - {"name", "args"}:
                problems.append(f"{where}: an example is {{\"name\", \"args\"}}")
                continue
            command = commands.get(ex["name"])
            if command is None:
                problems.append(f"{where}: {ex['name']} is not a catalogue command")
                continue
            schema = command.get("inputSchema") or command.get("args") or {}
            problems += [f"{where}: {ex['name']}: {e}" for e in errors(ex.get("args", {}), schema, "args")]
    return problems


def sync(root: Path, cat: dict, check: bool) -> bool:
    source, target = root / PAGES, root / TARGET
    if not source.is_dir():
        say(f"no guide pages at {PAGES.as_posix()}; nothing to copy")
        return False
    pages = {p.stem: p.read_bytes() for p in sorted(source.glob("*.md"))}
    held = {p.stem: p.read_bytes() for p in sorted(target.glob("*.md"))} if target.is_dir() else {}
    drift = sorted(n for n in set(pages) | set(held) if pages.get(n) != held.get(n))
    problems = validate({n: b.decode("utf-8") for n, b in pages.items()}, cat)
    for line in problems:
        say(line)
    count = sum(len(examples(b.decode("utf-8"))) for b in pages.values())
    if check:
        if drift:
            say(f"the guide pages in {TARGET.as_posix()} differ from the engine's ({', '.join(drift)}); run ./formshot agents sync")
        else:
            say(f"guide pages up to date ({len(pages)} pages, {count} examples, {len(problems)} problem(s))")
        return bool(drift or problems)
    target.mkdir(parents=True, exist_ok=True)
    for name in drift:
        path = target / f"{name}.md"
        if name in pages:
            path.write_bytes(pages[name])
        else:
            path.unlink()
    say(f"guide: {len(pages)} pages in {TARGET.as_posix()} ({len(drift)} written or removed), {count} examples checked, {len(problems)} problem(s)")
    return False
