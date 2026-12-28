import asyncio
import base64
import difflib
import os
import tempfile
import time
from dataclasses import dataclass, field
from pathlib import Path
from typing import Awaitable, Callable

from starlette.concurrency import run_in_threadpool

from app.engine import EngineError, EngineUnavailable, engine
from app.mcptools import places, profiles

GUIDE = "help.guide"
NO_GUIDE = ("This FormShot engine has no guide yet (its catalogue has no help.guide command). Work from the tool descriptions: "
            "read the scene with formshot_scene, look with formshot_look, and ask formshot_command_help for any command's schema.")
DONE = ("done", "failed", "cancelled")
LOOK_MAX = 768
NODE_LIMIT = 400
QUEUE_FORMATS = {".png": "png", ".jpg": "jpeg", ".jpeg": "jpeg", ".tif": "tiff", ".tiff": "tiff", ".exr": "exr", ".psd": "psd"}
STILL_FORMATS = {".png": "png", ".hdr": "hdr", ".exr": "exr"}
MODEL_SUFFIX = {"glb": ".glb", "obj": ".obj", "stl": ".stl", "ply": ".ply", "usda": ".usda", "usdc": ".usdc", "usd": ".usd", "usdz": ".usdz"}
SRGB_TO_ACESCG = ((0.613097, 0.339523, 0.047379), (0.070194, 0.916354, 0.013452), (0.020616, 0.109570, 0.869815))
VIEWS = {
    "front": ((0.0, 0.0, 1.0), (0.0, 1.0, 0.0)),
    "back": ((0.0, 0.0, -1.0), (0.0, 1.0, 0.0)),
    "left": ((-1.0, 0.0, 0.0), (0.0, 1.0, 0.0)),
    "right": ((1.0, 0.0, 0.0), (0.0, 1.0, 0.0)),
    "top": ((0.0, 1.0, 0.0), (0.0, 0.0, -1.0)),
    "three_quarter": ((0.62, 0.42, 0.66), (0.0, 1.0, 0.0)),
    "three_quarter_left": ((-0.62, 0.42, 0.66), (0.0, 1.0, 0.0)),
    "low_hero": ((0.35, 0.12, 0.93), (0.0, 1.0, 0.0)),
}
ID = {"type": ["integer", "string"]}
IDS = {"type": "array", "items": ID, "description": "Node ids as the scene gives them (decimal strings or numbers)"}
RGB = {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}
TYPES = {"string": str, "integer": int, "number": (int, float), "boolean": bool, "array": list, "object": dict}


class ToolError(Exception):
    pass


@dataclass
class Reply:
    payload: dict
    image: bytes | None = None


@dataclass
class Tool:
    name: str
    title: str
    description: str
    props: dict
    required: tuple
    handler: Callable[[dict, "Context"], Awaitable[Reply]]
    read_only: bool = False
    destructive: bool = False
    idempotent: bool = False
    open_world: bool = False
    restricted: bool = True
    caller_paths: tuple = ()

    def accepts(self, profile: str) -> dict:
        return {k: v for k, v in self.props.items() if profile != "restricted" or k not in self.caller_paths}

    def schema(self, profile: str) -> dict:
        return {"type": "object", "properties": self.accepts(profile), "required": list(self.required), "additionalProperties": False}

    def listing(self, profile: str) -> dict:
        return {"name": self.name, "title": self.title, "description": self.description, "inputSchema": self.schema(profile),
                "annotations": {"title": self.title, "readOnlyHint": self.read_only, "destructiveHint": self.destructive,
                                "idempotentHint": self.idempotent, "openWorldHint": self.open_world}}


@dataclass
class Context:
    profile: str
    agent: str
    notes: dict = field(default_factory=dict)


TOOLS: dict[str, Tool] = {}


def tool(name: str, title: str, description: str, props: dict | None = None, required: tuple = (), *, readOnlyHint: bool,
         destructiveHint: bool, idempotentHint: bool, openWorldHint: bool, **flags):
    hints = (readOnlyHint, destructiveHint, idempotentHint, openWorldHint)
    if not all(isinstance(h, bool) for h in hints):
        raise TypeError(f"{name}: readOnlyHint, destructiveHint, idempotentHint and openWorldHint are each true or false")
    if readOnlyHint and destructiveHint:
        raise TypeError(f"{name}: a read-only tool cannot be destructive")

    def wrap(fn):
        TOOLS[name] = Tool(name, title, description, props or {}, required, fn, read_only=readOnlyHint, destructive=destructiveHint,
                           idempotent=idempotentHint, open_world=openWorldHint, **flags)
        return fn
    return wrap


def available(profile: str) -> list[Tool]:
    return [t for t in TOOLS.values() if profile != "restricted" or t.restricted]


def check(spec: Tool, args: dict, profile: str) -> None:
    accepted = spec.accepts(profile)
    unknown = sorted(set(args) - set(accepted))
    if unknown:
        raise ToolError(f"{spec.name} does not take {', '.join(unknown)} in the {profile} profile; it takes {', '.join(sorted(accepted)) or 'no arguments'}")
    missing = [key for key in spec.required if key not in args]
    if missing:
        raise ToolError(f"{spec.name} needs {', '.join(missing)}")
    for key, value in args.items():
        kinds = spec.props[key].get("type")
        if kinds is None or value is None:
            continue
        kinds = kinds if isinstance(kinds, list) else [kinds]
        fits = any(isinstance(value, TYPES[k]) for k in kinds if k in TYPES)
        if isinstance(value, bool) and "boolean" not in kinds or not fits:
            raise ToolError(f"{spec.name}: {key} must be {' or '.join(kinds)}")


def needs_consent(spec: Tool, args: dict) -> bool:
    if spec.read_only:
        return False
    if spec.name == "formshot_run":
        return not engine.read_only(str(args.get("name") or ""))
    if spec.name == "formshot_batch":
        commands = args.get("commands") if isinstance(args.get("commands"), list) else []
        return not all(isinstance(c, dict) and engine.read_only(str(c.get("name") or "")) for c in commands)
    return True


async def run(name: str, args: dict | None = None, quiet: bool = False):
    call = engine.dispatch if quiet else engine.dispatch_outside
    try:
        reply = await run_in_threadpool(call, name, args or {}, *(() if quiet else ("mcp",)))
    except (EngineUnavailable, EngineError) as error:
        raise ToolError(f"{name}: {error}") from None
    if isinstance(reply, dict) and reply.get("ok") is False:
        failure = reply.get("error")
        raise ToolError(f"{name}: {failure.get('message') if isinstance(failure, dict) else failure}")
    return reply


async def catalogue() -> dict[str, dict]:
    try:
        listed = await run_in_threadpool(engine.catalogue)
    except (EngineUnavailable, EngineError) as error:
        raise ToolError(str(error)) from None
    commands = listed.get("commands") if isinstance(listed, dict) else listed
    return {c["name"]: c for c in commands if isinstance(c, dict) and isinstance(c.get("name"), str)} if isinstance(commands, list) else {}


async def grouped(label: str, steps: list[tuple[str, dict]]) -> list:
    await run("history.begin_group", {"label": label})
    done = []
    try:
        for name, args in steps:
            done.append(await run(name, args))
    except ToolError:
        await run("history.abandon_group")
        raise
    await run("history.end_group")
    return done


def compact_node(node: dict) -> dict:
    out = {k: node[k] for k in ("id", "name", "kind", "parent", "material", "visible", "triangles") if k in node}
    if node.get("children"):
        out["children"] = len(node["children"])
    return out


def material_rows(summary: dict) -> list[dict]:
    users: dict[str, list] = {}
    for node in summary.get("nodes") or []:
        if node.get("kind") == "part" and node.get("material") is not None:
            users.setdefault(str(node["material"]), []).append(node.get("id"))
    return [{"key": m.get("key"), "name": m.get("name"), "type": m.get("type_id"), "parts": users.get(str(m.get("key")), [])}
            for m in summary.get("materials") or []]


def camera_row(cam: dict) -> dict:
    return {k: cam[k] for k in ("index", "name", "active", "projection", "position", "target", "focal_length_mm", "f_number", "depth_of_field") if k in cam}


async def condensed() -> dict:
    summary = await run("scene.summary", quiet=True)
    bounds = await run("view.bounds", quiet=True) if (summary.get("counts") or {}).get("parts") else None
    nodes = summary.get("nodes") or []
    env = summary.get("environment") or {}
    rend = summary.get("render") or {}
    out = {
        "document": summary.get("document"),
        "counts": summary.get("counts"),
        "bounds": bounds,
        "nodes": [compact_node(n) for n in nodes[:NODE_LIMIT]],
        "materials": material_rows(summary),
        "cameras": [camera_row(c) for c in summary.get("cameras") or []],
        "environment": {k: env[k] for k in ("mode", "source", "background", "color", "intensity", "rotation_deg") if k in env},
        "ground": summary.get("ground"),
        "image": summary.get("image"),
        "render": {k: rend[k] for k in ("width", "height", "samples", "denoise", "passes") if k in rend},
        "selection": summary.get("selection"),
        "history": summary.get("history"),
    }
    if len(nodes) > NODE_LIMIT:
        out["nodes_note"] = f"{len(nodes)} nodes; the first {NODE_LIMIT} are listed. formshot_nodes filters by name or kind."
    return out


def to_acescg(value) -> list[float]:
    if isinstance(value, list) and len(value) == 3 and all(isinstance(v, (int, float)) for v in value):
        return [float(v) for v in value]
    text = str(value or "").strip().lstrip("#")
    if len(text) != 6:
        raise ToolError("colour is a display hex colour such as #c0392b, or three scene-linear ACEScg numbers")
    try:
        srgb = [int(text[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    except ValueError:
        raise ToolError("colour is a display hex colour such as #c0392b") from None
    linear = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    return [round(sum(row[i] * linear[i] for i in range(3)), 6) for row in SRGB_TO_ACESCG]


def integer_ids(ids) -> list[int]:
    out = []
    for value in ids if isinstance(ids, list) else []:
        try:
            out.append(int(value))
        except (TypeError, ValueError):
            raise ToolError(f"{value!r} is not a node id") from None
    return out


async def title() -> str:
    summary = await run("scene.summary", quiet=True)
    return places.stem((summary.get("document") or {}).get("title") or "formshot")


def absolute(path: str, what: str) -> Path:
    target = Path(str(path)).expanduser()
    if not target.is_absolute():
        raise ToolError(f"{what} must be an absolute path")
    return target


async def thumbnail(path: str, size: int = 512) -> bytes | None:
    try:
        out = await run("render.output_thumbnail", {"path": path, "size": size}, quiet=True)
    except ToolError:
        return None
    data = out.get("png_base64") if isinstance(out, dict) else None
    return base64.b64decode(data) if isinstance(data, str) and data else None


@tool("formshot_guide", "Read the FormShot guide",
      "Read FormShot's guide for agents: with no page, the list of pages; with a page, that page's text and its example commands. Read the index and the rules page before changing a scene.",
      {"page": {"type": "string", "description": "Page name from the index; leave out for the index"}},
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def guide(args: dict, ctx: Context) -> Reply:
    if GUIDE not in await catalogue():
        return Reply({"guide": None, "message": NO_GUIDE})
    return Reply(await run(GUIDE, {"page": args["page"]} if args.get("page") else {}, quiet=True))


@tool("formshot_scene", "Read the scene",
      "Summarise the open document: title and path, counts, world bounds (min, max, center, radius in metres), the node tree (ids, names, kinds, parents, materials), the materials with the parts wearing each, the cameras, environment, ground, image style, render size and samples, the selection and the undo history. Call this first and after changes.",
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def scene(args: dict, ctx: Context) -> Reply:
    return Reply(await condensed())


@tool("formshot_nodes", "List nodes",
      "List the document's nodes (groups, parts, lights, cutaways) with id, name, kind, parent, material and visibility; filter by words in the name or by kind.",
      {"query": {"type": "string", "description": "Words that must all appear in the node name, any case"},
       "kind": {"type": "string", "enum": ["group", "part", "light", "cutaway"]},
       "limit": {"type": "integer", "minimum": 1, "maximum": 2000, "default": 200}},
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def nodes(args: dict, ctx: Context) -> Reply:
    summary = await run("scene.summary", quiet=True)
    words = str(args.get("query") or "").lower().split()
    found = [compact_node(n) for n in summary.get("nodes") or []
             if (not args.get("kind") or n.get("kind") == args["kind"]) and all(w in str(n.get("name") or "").lower() for w in words)]
    limit = int(args.get("limit") or 200)
    return Reply({"total": len(found), "nodes": found[:limit]})


@tool("formshot_materials", "List materials",
      "List the document's materials with key, name, type and the part ids wearing each; with key, one material's full definition (parameters, texture slots, graph, labels).",
      {"key": {"type": ["integer", "string"], "description": "Material key for one material's full definition"}},
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def materials(args: dict, ctx: Context) -> Reply:
    if args.get("key") is not None:
        try:
            key = int(args["key"])
        except (TypeError, ValueError):
            raise ToolError("key is a material key such as 8") from None
        return Reply(await run("material.get", {"key": key}, quiet=True))
    return Reply({"materials": material_rows(await run("scene.summary", quiet=True))})


@tool("formshot_command_help", "Describe one engine command",
      "Give one engine command's description, input schema and hints, for use with formshot_run or formshot_batch. Close names are suggested when the name is unknown.",
      {"name": {"type": "string", "description": "Command name such as material.set_params"}}, ("name",),
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def command_help(args: dict, ctx: Context) -> Reply:
    listed = await catalogue()
    entry = listed.get(args["name"])
    if entry is None:
        near = difflib.get_close_matches(args["name"], list(listed), n=6, cutoff=0.5)
        raise ToolError(f"No command named {args['name']}" + (f"; close names: {', '.join(near)}" if near else ""))
    hints = entry.get("annotations") or {}
    return Reply({"name": entry["name"], "description": entry.get("description"), "inputSchema": entry.get("inputSchema") or entry.get("args"),
                  "readOnly": bool(hints.get("readOnlyHint")), "changes": entry.get("change"), "group": entry.get("group")})


@tool("formshot_run", "Run an engine command",
      "Run any engine command by name with its arguments, exactly as formshot_command_help describes it. Prefer the dedicated formshot_ tools where one fits. Each change is one undo step.",
      {"name": {"type": "string", "description": "Command name"}, "args": {"type": "object", "description": "The command's arguments"}},
      ("name",), readOnlyHint=False, destructiveHint=True, idempotentHint=False, openWorldHint=False, restricted=False)
async def run_command(args: dict, ctx: Context) -> Reply:
    name = args["name"]
    if name not in await catalogue():
        raise ToolError(f"No command named {name}; formshot_command_help suggests close names")
    result = await run(name, args.get("args") or {})
    return Reply(result if isinstance(result, dict) else {"result": result})


@tool("formshot_batch", "Run commands as one undo step",
      "Run several engine commands in order as one undo step with a label. The first failure stops the batch, undoes what it ran and answers the error with the failing index.",
      {"label": {"type": "string", "description": "Label of the undo step"},
       "commands": {"type": "array", "minItems": 1, "maxItems": 500, "description": "Commands to run in order",
                    "items": {"type": "object", "properties": {"name": {"type": "string"}, "args": {"type": "object"}}, "required": ["name"], "additionalProperties": False}}},
      ("label", "commands"), readOnlyHint=False, destructiveHint=True, idempotentHint=False, openWorldHint=False)
async def batch(args: dict, ctx: Context) -> Reply:
    listed = await catalogue()
    commands = args["commands"]
    studios: set[str] = set()
    if ctx.profile == "restricted" and any(isinstance(c, dict) and c.get("name") == "studio.apply" for c in commands):
        studios = {p.get("path") for p in (await run("studio.list", quiet=True)).get("presets") or [] if p.get("path")}
    for index, command in enumerate(commands):
        if not isinstance(command, dict) or not isinstance(command.get("name"), str):
            raise ToolError(f"commands[{index}] needs a name")
        if not isinstance(command.get("args", {}), dict):
            raise ToolError(f"commands[{index}].args must be an object")
        if command["name"] not in listed:
            raise ToolError(f"commands[{index}]: no command named {command['name']}")
        if ctx.profile == "restricted":
            refusal = profiles.restricted_refusal(command["name"], command.get("args") or {}, listed.get(command["name"]), studios)
            if refusal:
                raise ToolError(f"commands[{index}]: {refusal}")
    ctx.notes["label"] = args["label"]
    await run("history.begin_group", {"label": args["label"]})
    results = []
    for index, command in enumerate(commands):
        try:
            results.append(await run(command["name"], command.get("args") or {}))
        except ToolError as error:
            await run("history.abandon_group")
            raise ToolError(f"Batch stopped at commands[{index}] ({command['name']}) and was undone: {error}") from None
    await run("history.end_group")
    return Reply({"label": args["label"], "results": results})


@tool("formshot_undo", "Undo", "Undo the last change (a batch or a grouped tool call is one step).",
      readOnlyHint=False, destructiveHint=False, idempotentHint=False, openWorldHint=False)
async def undo(args: dict, ctx: Context) -> Reply:
    return Reply(await run("history.undo"))


@tool("formshot_redo", "Redo", "Redo the last undone change.",
      readOnlyHint=False, destructiveHint=False, idempotentHint=False, openWorldHint=False)
async def redo(args: dict, ctx: Context) -> Reply:
    return Reply(await run("history.redo"))


@tool("formshot_select", "Select nodes",
      "Select nodes in the document (what the window highlights and what selection-based commands act on).",
      {"ids": IDS, "mode": {"type": "string", "enum": ["replace", "add", "toggle", "remove"], "default": "replace"},
       "level": {"type": "string", "enum": ["part", "group", "material"]}}, ("ids",),
      readOnlyHint=False, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def select(args: dict, ctx: Context) -> Reply:
    return Reply(await run("selection.set", args))


@tool("formshot_frame", "Frame the view",
      "Move the active camera, keeping its direction, so the given nodes (or every visible part) fill the given share of the view. One undo step.",
      {"nodes": IDS, "fill": {"type": "number", "minimum": 0.05, "maximum": 1, "default": 0.8, "description": "Share of the shorter side of the view"}},
      readOnlyHint=False, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def frame(args: dict, ctx: Context) -> Reply:
    return Reply(await run("view.frame", args))


@tool("formshot_look", "Look at the current view",
      "Render the active camera's view quickly (few samples, denoised, at most 768 pixels on the long side) and return it as a picture to look at. It changes nothing. Look before and after changes.",
      {"size": {"type": "integer", "minimum": 64, "maximum": LOOK_MAX, "default": 512, "description": "Long side in pixels"},
       "samples": {"type": "integer", "minimum": 1, "maximum": 64, "default": 8, "description": "Samples per pixel; more is cleaner and slower"}},
      readOnlyHint=True, destructiveHint=False, idempotentHint=False, openWorldHint=False)
async def look(args: dict, ctx: Context) -> Reply:
    size = max(64, min(int(args.get("size") or 512), LOOK_MAX))
    samples = max(1, min(int(args.get("samples") or 8), 64))
    summary = await run("scene.summary", quiet=True)
    rend = summary.get("render") or {}
    width, height = int(rend.get("width") or 1920), int(rend.get("height") or 1080)
    scale = size / max(width, height, 1)
    width, height = max(16, round(width * scale)), max(16, round(height * scale))
    with tempfile.TemporaryDirectory(prefix="formshot-look-") as folder:
        target = os.path.join(folder, "look.png")
        out = await run("render.still", {"path": target, "width": width, "height": height, "samples": samples, "denoise": True}, quiet=True)
        picture = Path(target).read_bytes()
    active = next((camera_row(c) for c in summary.get("cameras") or [] if c.get("active")), None)
    return Reply({"width": width, "height": height, "samples": samples, "seconds": out.get("seconds"), "device": out.get("device"),
                  "note": out.get("note"), "camera": active}, picture)


@tool("formshot_library_search", "Search the material library",
      "Search FormShot's material library by words (name, tags, category, type), category or shelf. Answers preset ids for formshot_library_apply, ranked when searching.",
      {"query": {"type": "string", "description": "Words such as brushed steel or matte black plastic"},
       "category": {"type": "string", "description": "Category name or folder such as Metal or glass"},
       "shelf": {"type": "string", "enum": ["all", "favorites", "recent", "user"], "default": "all"},
       "limit": {"type": "integer", "minimum": 1, "maximum": 50, "default": 10},
       "offset": {"type": "integer", "minimum": 0, "default": 0}},
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def library_search(args: dict, ctx: Context) -> Reply:
    query = {k: v for k, v in args.items() if v is not None}
    query.setdefault("limit", 10)
    out = await run("library.list", query, quiet=True)
    presets = [{k: p.get(k) for k in ("id", "name", "category", "type", "tags")} for p in out.get("presets") or []]
    reply = {"total": out.get("total"), "presets": presets, "categories": {c.get("name"): c.get("count") for c in out.get("categories") or []}}
    if out.get("warnings"):
        reply["warnings"] = out["warnings"]
    return Reply(reply)


@tool("formshot_library_apply", "Apply a library material",
      "Put a library preset on parts as one undo step (it builds the material or reuses an identical one). scope group reaches every part of the nodes' parent group, same_material every part wearing the same material. colour tints the parts while keeping the preset's finish (a display hex such as #1f4e8c, or scene-linear ACEScg numbers).",
      {"id": {"type": "string", "description": "Preset id from formshot_library_search, such as metal/stainless-steel-brushed"},
       "nodes": {**IDS, "minItems": 1}, "scope": {"type": "string", "enum": ["part", "group", "same_material"], "default": "part"},
       "colour": {"type": ["string", "array"], "description": "Optional tint: #rrggbb or [r, g, b] in ACEScg"}}, ("id", "nodes"),
      readOnlyHint=False, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def library_apply(args: dict, ctx: Context) -> Reply:
    apply = {k: args[k] for k in ("id", "nodes", "scope") if k in args}
    if args.get("colour") is None:
        return Reply(await run("library.apply", apply))
    tint = to_acescg(args["colour"])
    await run("history.begin_group", {"label": f"Apply {args['id']}"})
    try:
        applied = await run("library.apply", apply)
        parts = integer_ids(applied.get("parts"))
        if parts:
            await run("scene.set_part_colour", {"ids": parts, "colour": tint})
    except ToolError:
        await run("history.abandon_group")
        raise
    await run("history.end_group")
    return Reply({**applied, "colour": tint})


@tool("formshot_studio_list", "List studio presets",
      "List the studio presets (lights, environment, ground, cameras and look in one set-up): id, name, description, lights and views. Apply one with formshot_studio_apply.",
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def studio_list(args: dict, ctx: Context) -> Reply:
    out = await run("studio.list", quiet=True)
    rows = [{"id": p.get("id"), "name": p.get("name"), "description": p.get("description"), "source": p.get("source"),
             "lights": [l.get("name") for l in p.get("lights") or []], "views": [v.get("name") for v in p.get("views") or []],
             "valid": p.get("valid"), **({"error": p["error"]} if p.get("error") else {})} for p in out.get("presets") or []]
    reply = {"presets": rows}
    if out.get("warnings"):
        reply["warnings"] = out["warnings"]
    return Reply(reply)


@tool("formshot_studio_apply", "Apply a studio preset",
      "Apply a studio preset to the product as one undo step: its lights, environment, ground, cameras, render settings and look, fitted to the product's size. Applying another preset replaces the previous studio's lights.",
      {"preset": {"type": "string", "description": "Preset id or name from formshot_studio_list"},
       "nodes": {**IDS, "description": "The product's nodes (default every visible part)"},
       "front": {"type": "string", "enum": ["+z", "-z", "+x", "-x"], "description": "Product axis that faces the studio's front"},
       "centre": {"type": "boolean", "description": "Centre the product over the origin"},
       "stand": {"type": "boolean", "description": "Stand the product on the ground"},
       "keep_cameras": {"type": "boolean", "description": "Keep the document's cameras and add the preset's after them"},
       "keep_lights": {"type": "boolean", "description": "Keep earlier studios' lights"}}, ("preset",),
      readOnlyHint=False, destructiveHint=False, idempotentHint=False, openWorldHint=False)
async def studio_apply(args: dict, ctx: Context) -> Reply:
    wanted = args["preset"].strip()
    presets = (await run("studio.list", quiet=True)).get("presets") or []
    found = next((p for p in presets if wanted in (p.get("id"), p.get("path"))), None) or \
        next((p for p in presets if str(p.get("name") or "").lower() == wanted.lower()), None)
    if found is None:
        if ctx.profile != "restricted" and wanted.endswith(".json") and Path(wanted).is_absolute():
            found = {"path": wanted, "id": Path(wanted).stem}
        else:
            raise ToolError(f"No studio preset {wanted!r}; formshot_studio_list names them: {', '.join(str(p.get('id')) for p in presets)}")
    options = {k: args[k] for k in ("nodes", "front", "centre", "stand", "keep_cameras", "keep_lights") if k in args}
    out = await run("studio.apply", {"preset": found["path"], **options})
    return Reply({"applied": found.get("id"), **(out if isinstance(out, dict) else {})})


@tool("formshot_camera_set", "Set the camera",
      "Set up the active camera in one undo step: choose a saved camera, turn to a named view around the product (front, back, left, right, top, three_quarter, three_quarter_left, low_hero), place it, change the lens, and frame the product. Give only what should change; answers the camera.",
      {"camera": {"type": ["integer", "string"], "description": "Saved camera to make active: index or name"},
       "view": {"type": "string", "enum": list(VIEWS), "description": "Turn to this view around the product, then frame it"},
       "position": {**RGB, "description": "Camera position in metres"}, "target": {**RGB, "description": "Point looked at, metres"},
       "up": {**RGB, "description": "Up direction"},
       "focal_length_mm": {"type": "number", "minimum": 1}, "f_number": {"type": "number", "minimum": 0.5},
       "focus_distance_m": {"type": "number", "minimum": 0}, "depth_of_field": {"type": "boolean"},
       "sensor_width_mm": {"type": "number", "minimum": 1},
       "projection": {"type": "string", "enum": ["perspective", "orthographic", "shifted_perspective", "fisheye", "equirectangular", "cylindrical"]},
       "ortho_height": {"type": "number", "exclusiveMinimum": 0},
       "frame": {"type": "boolean", "description": "Frame the visible parts after the change (always on with view)"},
       "fill": {"type": "number", "minimum": 0.05, "maximum": 1, "default": 0.8, "description": "Share of the view the product fills when framing"}},
      readOnlyHint=False, destructiveHint=False, idempotentHint=False, openWorldHint=False)
async def camera_set(args: dict, ctx: Context) -> Reply:
    steps: list[tuple[str, dict]] = []
    if args.get("camera") is not None:
        cams = (await run("scene.summary", quiet=True)).get("cameras") or []
        pick = args["camera"]
        index = next((c.get("index") for c in cams if (isinstance(pick, int) and c.get("index") == pick) or str(c.get("name") or "").lower() == str(pick).lower()), None)
        if index is None:
            raise ToolError(f"No saved camera {pick!r}; the cameras are {', '.join(repr(c.get('name')) for c in cams)}")
        steps.append(("camera.set_active", {"index": index}))
    lens = {k: args[k] for k in ("position", "target", "up", "focal_length_mm", "f_number", "focus_distance_m", "depth_of_field",
                                 "sensor_width_mm", "projection", "ortho_height") if k in args}
    if args.get("view"):
        bounds = await run("view.bounds", quiet=True)
        centre, radius = bounds.get("center") or [0, 0, 0], float(bounds.get("radius") or 1.0)
        way, up = VIEWS[args["view"]]
        norm = sum(c * c for c in way) ** 0.5
        lens.setdefault("position", [round(centre[i] + way[i] / norm * radius * 4.0, 6) for i in range(3)])
        lens.setdefault("target", list(centre))
        lens.setdefault("up", list(up))
    if lens:
        steps.append(("camera.set", lens))
    if args.get("frame") or args.get("view"):
        steps.append(("view.frame", {"fill": args.get("fill", 0.8)}))
    if not steps:
        raise ToolError("Give a camera, a view or the fields to change")
    await grouped("Camera", steps)
    return Reply(await run("camera.get", quiet=True))


@tool("formshot_open", "Open a file",
      "Open a .fshot project, or a model file (glb, gltf, obj, stl, ply, 3mf, fbx, usd, usdz, 3dm, ifc, step, iges) as a new document with the camera framed. Unsaved changes in the current document are replaced (they stay in the recovery journal). Answers the new scene.",
      {"path": {"type": "string", "description": "Absolute path of the file"},
       "units": {"type": "string", "enum": ["auto", "mm", "cm", "m", "in", "ft"]}, "up_axis": {"type": "string", "enum": ["auto", "y", "z"]},
       "center": {"type": "boolean"}, "stand_on_floor": {"type": "boolean"},
       "template": {"type": "string", "description": "Material template id applied to the imported parts"}}, ("path",),
      readOnlyHint=False, destructiveHint=True, idempotentHint=False, openWorldHint=False)
async def open_file(args: dict, ctx: Context) -> Reply:
    target = absolute(args["path"], "path")
    if ctx.profile == "restricted" and not places.inside(target, places.roots()):
        raise ToolError("The restricted profile opens files only from the projects folder, the agent output folder and the temporary folder")
    out = await run("file.open", {**args, "path": str(target)})
    warnings = ((out.get("import") or {}).get("report") or {}).get("warnings") if isinstance(out, dict) else None
    return Reply({"opened": str(target), "warnings": warnings or [], "scene": await condensed()})


@tool("formshot_import", "Import a model",
      "Import a model file into the open document as one undo step, with clean-up (units, up axis, standing on the floor). Answers the new node ids.",
      {"path": {"type": "string", "description": "Absolute path of the model file"},
       "units": {"type": "string", "enum": ["auto", "mm", "cm", "m", "in", "ft"]}, "up_axis": {"type": "string", "enum": ["auto", "y", "z"]},
       "center": {"type": "boolean"}, "stand_on_floor": {"type": "boolean"}, "merge": {"type": "boolean"},
       "frame": {"type": "boolean", "description": "Frame the camera on the result"},
       "template": {"type": "string", "description": "Material template id applied to the imported parts"}}, ("path",),
      readOnlyHint=False, destructiveHint=False, idempotentHint=False, openWorldHint=False, restricted=False)
async def import_file(args: dict, ctx: Context) -> Reply:
    out = await run("file.import", {**args, "path": str(absolute(args["path"], "path"))})
    return Reply({k: out.get(k) for k in ("created", "report", "source") if isinstance(out, dict) and k in out})


@tool("formshot_save", "Save the document",
      "Save the document to its own .fshot file. A document that was never saved goes into the agent output folder under its title; the reply gives the path.",
      readOnlyHint=False, destructiveHint=True, idempotentHint=True, openWorldHint=False)
async def save(args: dict, ctx: Context) -> Reply:
    summary = await run("scene.summary", quiet=True)
    own = (summary.get("document") or {}).get("path")
    if own:
        return Reply(await run("file.save"))
    target = places.free(places.agent_output(), places.stem((summary.get("document") or {}).get("title")), ".fshot")
    return Reply(await run("file.save", {"path": str(target)}))


@tool("formshot_save_as", "Save the document as",
      "Save the document as a .fshot project at a new path, which becomes its own path.",
      {"path": {"type": "string", "description": "Absolute path ending in .fshot"}}, ("path",),
      readOnlyHint=False, destructiveHint=True, idempotentHint=True, openWorldHint=False, restricted=False)
async def save_as(args: dict, ctx: Context) -> Reply:
    target = absolute(args["path"], "path")
    if target.suffix.lower() != ".fshot":
        raise ToolError("path must end in .fshot")
    return Reply(await run("file.save", {"path": str(target)}))


@tool("formshot_render", "Render to a file",
      "Render the document at final quality to a file and wait for it (up to timeout seconds), then answer the files written and a downscaled picture. With no path the picture goes into the agent output folder. format png, jpeg, tiff, exr or psd; camera an index, a name, active or all. A render still running at the timeout keeps going: follow it with formshot_queue.",
      {"path": {"type": "string", "description": "Absolute target file; its extension sets the format"},
       "name": {"type": "string", "description": "File name template without extension when path is absent; tokens {project} {camera} {pass} {date} {time} {frame} {width} {height} {samples}"},
       "format": {"type": "string", "enum": ["png", "jpeg", "tiff", "exr", "psd"]},
       "camera": {"type": ["integer", "string"]}, "width": {"type": "integer", "minimum": 1, "maximum": 16384},
       "height": {"type": "integer", "minimum": 1, "maximum": 16384}, "samples": {"type": "integer", "minimum": 1},
       "denoise": {"type": "boolean"}, "transparent": {"type": "boolean"},
       "timeout": {"type": "number", "minimum": 1, "maximum": 600, "default": 180, "description": "Seconds to wait"}},
      readOnlyHint=False, destructiveHint=True, idempotentHint=False, openWorldHint=False, caller_paths=("path",))
async def render(args: dict, ctx: Context) -> Reply:
    if any(mark in str(args.get("name") or "") for mark in ("/", "\\", "..")):
        raise ToolError("name is a file name template, not a path: leave out slashes and ..")
    job = {k: args[k] for k in ("camera", "width", "height", "samples", "denoise", "transparent") if k in args}
    if args.get("path"):
        target = absolute(args["path"], "path")
        kind = QUEUE_FORMATS.get(target.suffix.lower())
        if kind is None:
            raise ToolError(f"path must end in one of {', '.join(sorted(QUEUE_FORMATS))}")
        stem = target.stem
        if args.get("camera") == "all":
            if "{" in stem or "}" in stem:
                raise ToolError("with camera all the file name cannot hold { or }")
            stem += "_{camera}"
        job.update(folder=str(target.parent), name=stem, format=args.get("format") or kind, overwrite=True)
    else:
        job.update(folder=str(places.agent_output()), name=args.get("name") or "{project}_{camera}_{date}_{time}", format=args.get("format") or "png")
    added = await run("render.queue_add", job)
    ids = set(added.get("ids") or [])
    wait = float(args.get("timeout") or 180)
    deadline = time.monotonic() + wait
    while True:
        listed = await run("render.queue_list", quiet=True)
        mine = [j for j in listed.get("jobs") or [] if j.get("id") in ids]
        if mine and all(j.get("state") in DONE for j in mine):
            break
        if time.monotonic() >= deadline:
            return Reply({"state": "running", "jobs": [queue_row(j) for j in mine],
                          "message": f"Still rendering after {wait:.0f} s; it keeps going. formshot_queue follows it, formshot_stop cancels it."})
        await asyncio.sleep(0.5)
    files = [f.get("path") if isinstance(f, dict) else f for j in mine for f in j.get("files") or []]
    failed = [j for j in mine if j.get("state") != "done"]
    if failed and not files:
        raise ToolError("; ".join(f"job {j.get('id')} {j.get('state')}: {j.get('error') or 'no reason given'}" for j in failed))
    picture = await thumbnail(files[0], 768) if files else None
    return Reply({"files": files, "jobs": [queue_row(j) for j in mine]}, picture)


@tool("formshot_export", "Export a model or picture",
      "Export the document as a model file (kind model: glb, obj, stl, ply, usda, usdc, usd or usdz, by extension or format) or render a still picture to a file and wait for it (kind picture: png, hdr or exr). With no path the file goes into the agent output folder under the document's title.",
      {"kind": {"type": "string", "enum": ["model", "picture"]},
       "path": {"type": "string", "description": "Absolute target file"},
       "format": {"type": "string", "enum": ["glb", "obj", "stl", "ply", "usda", "usdc", "usd", "usdz", "png", "hdr", "exr"]},
       "selection_only": {"type": "boolean", "description": "model: only the selected nodes"},
       "bake": {"type": "boolean", "description": "model: bake materials the format cannot carry into pictures"},
       "width": {"type": "integer", "minimum": 1}, "height": {"type": "integer", "minimum": 1},
       "samples": {"type": "integer", "minimum": 1}, "transparent": {"type": "boolean"}, "denoise": {"type": "boolean"}},
      ("kind",), readOnlyHint=False, destructiveHint=True, idempotentHint=False, openWorldHint=False, restricted=False)
async def export(args: dict, ctx: Context) -> Reply:
    model = args["kind"] == "model"
    allowed = ("selection_only", "bake") if model else ("width", "height", "samples", "transparent", "denoise")
    stray = [k for k in ("selection_only", "bake", "width", "height", "samples", "transparent", "denoise") if k in args and k not in allowed]
    if stray:
        raise ToolError(f"{', '.join(stray)} do not apply to a {args['kind']} export")
    fmt = args.get("format")
    if model and fmt and fmt not in MODEL_SUFFIX or not model and fmt and fmt not in STILL_FORMATS.values():
        raise ToolError(f"format {fmt} is not a {args['kind']} format")
    if args.get("path"):
        target = absolute(args["path"], "path")
    else:
        suffix = MODEL_SUFFIX.get(fmt or "glb") if model else f".{fmt or 'png'}"
        target = places.free(places.agent_output(), await title(), suffix)
    options = {k: args[k] for k in allowed if k in args}
    if model:
        out = await run("export.model", {"path": str(target), **({"format": fmt} if fmt else {}), **options})
        return Reply(out if isinstance(out, dict) else {"path": str(target)})
    if target.suffix.lower() not in STILL_FORMATS:
        raise ToolError("a picture export path ends in .png, .hdr or .exr; formshot_render writes jpeg, tiff and psd")
    out = await run("render.still", {"path": str(target), **options}, quiet=True)
    picture = await thumbnail(str(target), 768) if target.suffix.lower() in (".png", ".exr") else None
    return Reply(out if isinstance(out, dict) else {"path": str(target)}, picture)


def queue_row(job: dict) -> dict:
    return {"id": job.get("id"), "state": job.get("state"), "progress": job.get("progress"), "camera": (job.get("camera") or {}).get("name"),
            "size": [job.get("width"), job.get("height")], "samples": job.get("samples"), "eta_seconds": job.get("eta_seconds"),
            "files": [f.get("path") if isinstance(f, dict) else f for f in job.get("files") or []], "error": job.get("error"),
            "note": job.get("note"), "label": job.get("label")}


@tool("formshot_queue", "Read the render queue",
      "List the render queue: each job's state (queued, running, writing, done, failed, cancelled), progress, files written and error, and whether the queue is paused.",
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def queue(args: dict, ctx: Context) -> Reply:
    out = await run("render.queue_list", quiet=True)
    return Reply({"paused": out.get("paused"), "counts": out.get("counts"), "jobs": [queue_row(j) for j in out.get("jobs") or []]})


@tool("formshot_stop", "Stop rendering",
      "Cancel one render job by id, or with no job cancel every queued and running job and stop the background preview render.",
      {"job": {"type": "integer", "minimum": 1, "description": "Job id from formshot_queue"}},
      readOnlyHint=False, destructiveHint=True, idempotentHint=True, openWorldHint=False)
async def stop(args: dict, ctx: Context) -> Reply:
    if args.get("job") is not None:
        return Reply(await run("render.queue_cancel", {"id": args["job"]}))
    listed = await run("render.queue_list", quiet=True)
    cancelled = []
    for job in listed.get("jobs") or []:
        if job.get("state") not in DONE:
            await run("render.queue_cancel", {"id": job.get("id")})
            cancelled.append(job.get("id"))
    await run("render.stop")
    return Reply({"cancelled": cancelled, "preview_stopped": True})
