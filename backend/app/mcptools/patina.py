from pathlib import Path

from starlette.concurrency import run_in_threadpool

from app import android, form_patina
from app.mcptools.curated import IDS, Context, Reply, ToolError, run, tool


async def ask(work, *args, **named):
    if android.on():
        raise ToolError(android.DOWNLOADS.format(what="FormMaterials"))
    try:
        return await run_in_threadpool(work, *args, **named)
    except form_patina.PatinaError as error:
        hint = next((d["hint"] for d in error.diagnostics if d["severity"] == "error" and d.get("hint")), "")
        raise ToolError(f"{error} {hint}".strip()) from None


@tool("formshot_formmaterials_info", "Read the FormMaterials presets and guide", form_patina.INFO_TEXT,
      {"topic": {"type": "string", "enum": ["status", "recipes", "recipe", "guide", "nodes", "node", "shapes", "kinds"]},
       "name": {"type": "string", "maxLength": 120, "description": "The recipe id, the guide page or the node"}}, ("topic",),
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def info(args: dict, ctx: Context) -> Reply:
    return Reply({"topic": args["topic"], "text": await ask(form_patina.told, args["topic"], args.get("name"))})


@tool("formshot_formmaterials_preview", "Preview a FormMaterials preset", form_patina.PREVIEW_TEXT,
      {**form_patina.RECIPE_PROPS, "sheet": {"type": "boolean", "default": False}},
      readOnlyHint=True, destructiveHint=False, idempotentHint=True, openWorldHint=False)
async def preview(args: dict, ctx: Context) -> Reply:
    made = await ask(form_patina.preview, args.get("id"), args.get("text"), bool(args.get("sheet")))
    return Reply({"id": made["id"], "warnings": made["warnings"], "seconds": made["seconds"]}, Path(made["path"]).read_bytes())


@tool("formshot_formmaterials_apply", "Use a FormMaterials preset",
      "Make a FormMaterials preset's maps and add it to the document at its real size, as one undo step; with nodes it also goes on those parts. Give id or text as for formshot_formmaterials_preview, and look at the preview first.",
      {**form_patina.RECIPE_PROPS, "name": form_patina.NAME_PROP, "size": form_patina.SIZE_PROP, "nodes": {**IDS, "minItems": 1}},
      readOnlyHint=False, destructiveHint=False, idempotentHint=False, openWorldHint=False)
async def apply(args: dict, ctx: Context) -> Reply:
    made = await ask(form_patina.make, args.get("id"), args.get("text"), args.get("name"), args.get("size") or 2048)
    await run("history.begin_group", {"label": f"Apply {made['title']}"})
    try:
        added = await run("material.import_maps", {"path": made["folder"], "projection": "triplanar", "name": made["title"]})
        key = (added.get("keys") or [None])[0]
        if key is None:
            raise ToolError("The material was not added")
        if args.get("nodes"):
            await run("material.assign", {"ids": args["nodes"], "material": key})
        await run("history.end_group")
    except ToolError:
        await run("history.abandon_group", quiet=True)
        raise
    return Reply({"material": key, "name": made["title"], "recipe": made["recipe"], "size_m": made["size_m"], "nodes": args.get("nodes") or [], "warnings": added.get("warnings")})


@tool("formshot_formmaterials_shape", "Add a FormMaterials model",
      "Build one of the models of FormMaterials (formshot_formmaterials_info with topic shapes lists them) and add it to the scene in metres, standing on the floor. wear ages it from 0 (new) to 1 (a wreck). The first build takes from one to several minutes.",
      {"shape": {"type": "string", "maxLength": 60}, "wear": {"type": "number", "minimum": 0, "maximum": 1, "default": 0}}, ("shape",),
      readOnlyHint=False, destructiveHint=False, idempotentHint=False, openWorldHint=False)
async def shape(args: dict, ctx: Context) -> Reply:
    made = await ask(form_patina.build_shape, args["shape"], float(args.get("wear") or 0.0))
    added = await run("file.import", {"path": made["path"], "units": "m", "stand_on_floor": True})
    return Reply({"created": added.get("created"), "name": made["title"], "triangles": made["triangles"], "size_m": made["size_m"]})
