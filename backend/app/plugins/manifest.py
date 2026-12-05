import json
import re
from pathlib import Path

API = 1
FILE = "plugin.json"
ID = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*\Z")
NAME = re.compile(r"^[a-z0-9]+([._-][a-z0-9]+)*\Z")
VERSION = re.compile(r"^\d+\.\d+\.\d+\Z")
ID_LIMIT = 48
TEXT_LIMIT = 200
DESCRIPTION_LIMIT = 2000
MANIFEST_LIMIT = 256 * 1024
MENUS = ("Plugins", "Render", "Material", "Scene")
KINDS = ("number", "text", "toggle", "choice", "colour", "file", "folder", "label", "button")
EVENTS = ("selection", "saved", "render_finished", "imported", "opened", "panel_opened")
TOP = {"id", "name", "version", "api", "description", "author", "main", "materials", "commands", "panels", "events"}
COMMAND = {"id", "title", "menu", "keys"}
PANEL = {"id", "title", "fields"}
FIELD = {"id", "kind", "label", "default", "min", "max", "step", "options"}
LIST_LIMIT = 64


class Invalid(ValueError):
    pass


def _text(value, what: str, limit: int = TEXT_LIMIT, empty: bool = False) -> str:
    if not isinstance(value, str) or (not empty and not value.strip()):
        raise Invalid(f"{what} must be a non-empty string")
    if len(value) > limit:
        raise Invalid(f"{what} is longer than {limit} characters")
    return value


def _keys(obj, allowed: set, what: str) -> dict:
    if not isinstance(obj, dict):
        raise Invalid(f"{what} must be an object")
    extra = sorted(set(obj) - allowed)
    if extra:
        raise Invalid(f"{what} has the unknown key {extra[0]!r}")
    return obj


def inside(folder: Path, rel, what: str, want_dir: bool) -> Path:
    raw = _text(rel, what)
    if "\\" in raw or raw.startswith("/") or re.match(r"^[A-Za-z]:", raw):
        raise Invalid(f"{what} {raw!r} must be a path relative to the plugin folder, written with /")
    parts = [p for p in raw.split("/") if p not in ("", ".")]
    if not parts or ".." in parts:
        raise Invalid(f"{what} {raw!r} leaves the plugin folder")
    base = folder.resolve()
    target = (folder / "/".join(parts)).resolve()
    if target != base and base not in target.parents:
        raise Invalid(f"{what} {raw!r} leaves the plugin folder")
    if want_dir and not target.is_dir():
        raise Invalid(f"{what} {raw!r} is not a folder in the plugin")
    if not want_dir and not target.is_file():
        raise Invalid(f"{what} {raw!r} is not a file in the plugin")
    return target


def _number(value, what: str):
    if isinstance(value, bool) or not isinstance(value, (int, float)):
        raise Invalid(f"{what} must be a number")
    return value


def _field(raw, where: str) -> dict:
    f = _keys(raw, FIELD, where)
    fid = _text(f.get("id"), f"{where} id", 48)
    if not NAME.match(fid):
        raise Invalid(f"{where} id {fid!r} must be lower case letters, digits, dots, dashes or underscores")
    kind = f.get("kind")
    if kind not in KINDS:
        raise Invalid(f"{where} kind must be one of {', '.join(KINDS)}")
    out = {"id": fid, "kind": kind, "label": _text(f.get("label"), f"{where} label")}
    for key in ("min", "max", "step"):
        if key in f:
            if kind != "number":
                raise Invalid(f"{where} has {key} but is not a number field")
            out[key] = _number(f[key], f"{where} {key}")
    if "options" in f or kind == "choice":
        if kind != "choice":
            raise Invalid(f"{where} has options but is not a choice field")
        options = f.get("options")
        if not isinstance(options, list) or not options or len(options) > LIST_LIMIT or not all(isinstance(o, str) and o for o in options):
            raise Invalid(f"{where} options must be a list of 1 to {LIST_LIMIT} non-empty strings")
        out["options"] = options
    if "default" in f:
        out["default"] = _default(kind, f["default"], out, where)
    return out


def _default(kind: str, value, field: dict, where: str):
    if kind == "number":
        return _number(value, f"{where} default")
    if kind == "toggle":
        if not isinstance(value, bool):
            raise Invalid(f"{where} default must be true or false")
        return value
    if kind == "choice":
        if value not in field["options"]:
            raise Invalid(f"{where} default must be one of its options")
        return value
    if kind == "colour":
        if not isinstance(value, str) or not re.match(r"^#[0-9a-fA-F]{6}\Z", value):
            raise Invalid(f"{where} default must be a colour written #rrggbb")
        return value
    if kind == "button":
        raise Invalid(f"{where} is a button and has no default")
    return _text(value, f"{where} default", 4096, empty=True)


def initial(field: dict):
    if "default" in field:
        return field["default"]
    return {"number": field.get("min", 0), "toggle": False, "choice": (field.get("options") or [""])[0], "colour": "#ffffff",
            "label": None, "button": None}.get(field["kind"], "")


def load(folder: Path, expect_id: str | None = None) -> dict:
    path = folder / FILE
    if path.is_symlink() or not path.is_file():
        raise Invalid(f"the folder has no {FILE}")
    if path.stat().st_size > MANIFEST_LIMIT:
        raise Invalid(f"{FILE} is larger than {MANIFEST_LIMIT // 1024} KB")
    try:
        raw = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, ValueError) as error:
        raise Invalid(f"{FILE} is not readable JSON: {error}") from None
    return check(raw, folder, expect_id)


def check(raw, folder: Path, expect_id: str | None = None) -> dict:
    m = _keys(raw, TOP, FILE)
    pid = _text(m.get("id"), "id", ID_LIMIT)
    if not ID.match(pid):
        raise Invalid(f"id {pid!r} must be lower case letters and digits joined by single dashes")
    if expect_id is not None and pid != expect_id:
        raise Invalid(f"id {pid!r} differs from its folder name {expect_id!r}")
    if m.get("api") != API:
        raise Invalid(f"api must be {API}; this FormShot hosts plugin API {API}")
    version = _text(m.get("version"), "version", 32)
    if not VERSION.match(version):
        raise Invalid("version must be written x.y.z")
    out = {"id": pid, "name": _text(m.get("name"), "name", 80), "version": version, "api": API,
           "description": _text(m.get("description"), "description", DESCRIPTION_LIMIT, empty=True)}
    if "author" in m:
        out["author"] = _text(m["author"], "author")
    if "main" in m:
        inside(folder, m["main"], "main", want_dir=False)
        if not str(m["main"]).endswith(".py"):
            raise Invalid("main must name a .py file")
        out["main"] = m["main"]
    if "materials" in m:
        inside(folder, m["materials"], "materials", want_dir=True)
        out["materials"] = m["materials"]
    commands = m.get("commands", [])
    if not isinstance(commands, list) or len(commands) > LIST_LIMIT:
        raise Invalid(f"commands must be a list of at most {LIST_LIMIT}")
    out["commands"] = []
    for i, raw_cmd in enumerate(commands):
        c = _keys(raw_cmd, COMMAND, f"commands[{i}]")
        cid = _text(c.get("id"), f"commands[{i}] id", 48)
        if not NAME.match(cid):
            raise Invalid(f"commands[{i}] id {cid!r} must be lower case letters, digits, dots, dashes or underscores")
        item = {"id": cid, "title": _text(c.get("title"), f"commands[{i}] title", 80), "menu": c.get("menu", "Plugins")}
        if item["menu"] not in MENUS:
            raise Invalid(f"commands[{i}] menu must be one of {', '.join(MENUS)}")
        if "keys" in c:
            item["keys"] = _text(c["keys"], f"commands[{i}] keys", 40)
        out["commands"].append(item)
    panels = m.get("panels", [])
    if not isinstance(panels, list) or len(panels) > LIST_LIMIT:
        raise Invalid(f"panels must be a list of at most {LIST_LIMIT}")
    out["panels"] = []
    for i, raw_panel in enumerate(panels):
        p = _keys(raw_panel, PANEL, f"panels[{i}]")
        panel_id = _text(p.get("id"), f"panels[{i}] id", 48)
        if not NAME.match(panel_id):
            raise Invalid(f"panels[{i}] id {panel_id!r} must be lower case letters, digits, dots, dashes or underscores")
        fields = p.get("fields")
        if not isinstance(fields, list) or not fields or len(fields) > LIST_LIMIT:
            raise Invalid(f"panels[{i}] fields must be a list of 1 to {LIST_LIMIT}")
        made = [_field(f, f"panels[{i}].fields[{j}]") for j, f in enumerate(fields)]
        if len({f["id"] for f in made}) != len(made):
            raise Invalid(f"panels[{i}] names a field id twice")
        out["panels"].append({"id": panel_id, "title": _text(p.get("title"), f"panels[{i}] title", 80), "fields": made})
    events = m.get("events", [])
    if not isinstance(events, list) or not all(e in EVENTS for e in events):
        raise Invalid(f"events must be a list of {', '.join(EVENTS)}")
    out["events"] = list(dict.fromkeys(events))
    for what, items in (("command", out["commands"]), ("panel", out["panels"])):
        if len({x["id"] for x in items}) != len(items):
            raise Invalid(f"a {what} id is used twice")
    if "main" not in out and (out["commands"] or out["panels"] or out["events"]):
        raise Invalid("commands, panels and events need code: add main")
    if "main" not in out and "materials" not in out:
        raise Invalid("a plugin needs main, materials or both")
    return out
