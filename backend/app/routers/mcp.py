import base64
import json
import time
import urllib.parse

from fastapi import APIRouter, Request, Response
from starlette.concurrency import run_in_threadpool

from app import __version__
from app.agent import agent_programs, consent, events, paths
from app.engine import EngineError, EngineUnavailable, engine, frame_bytes
from app.mcptools import curated, profiles

router = APIRouter()
VERSIONS = ["2026-07-28", "2025-11-25"]
CACHE_HINTS = {"ttlMs": 300_000, "cacheScope": "public"}
AGENT_HEADER = "x-formshot-agent"
INSTRUCTIONS = (
    "FormShot is a 3D product renderer running on this computer; these tools are its engine's commands and change the scene it holds, "
    "which the FormShot window shows live when it is open. Read the scene before changing it, render a preview to look at a change, "
    "and remember that every change is one undoable step."
)
GUIDED = (
    " Start with formshot_guide (the index, then the rules page), read with formshot_scene, look with formshot_look before and after a change, "
    "dress parts with formshot_library_search and formshot_library_apply, light with formshot_studio_apply, aim with formshot_camera_set, "
    "and write pictures with formshot_render."
)


def _local_origin(origin: str | None) -> bool:
    if not origin:
        return True
    host = urllib.parse.urlparse(origin).hostname or ""
    return host in ("localhost", "127.0.0.1", "::1", "tauri.localhost") or origin.startswith("tauri://")


def _ok(req_id, result: dict, modern: bool, cacheable: bool = False) -> dict:
    extra = {"resultType": "complete", **(CACHE_HINTS if cacheable else {})} if modern else {}
    return {"jsonrpc": "2.0", "id": req_id, "result": {**result, **extra}}


def _err(req_id, code: int, message: str) -> dict:
    return {"jsonrpc": "2.0", "id": req_id, "error": {"code": code, "message": message}}


def _reply(payload: dict, status: int = 200) -> Response:
    return Response(content=json.dumps(payload), media_type="application/json", status_code=status)


def tools(profile: str = "full") -> list[dict]:
    listed = engine.catalogue()
    commands = listed.get("commands") if isinstance(listed, dict) else listed
    out = [t.listing(profile) for t in curated.available(profile)]
    for c in commands if isinstance(commands, list) else []:
        if not isinstance(c, dict) or not isinstance(c.get("name"), str) or not profiles.catalogue_tool(c, profile):
            continue
        schema = c.get("inputSchema") if isinstance(c.get("inputSchema"), dict) else {"type": "object"}
        hints = c.get("annotations") if isinstance(c.get("annotations"), dict) else {}
        out.append({"name": c["name"], "title": str(c.get("label") or c["name"]), "description": str(c.get("description") or c.get("label") or c["name"]),
                    "inputSchema": schema, "annotations": hints})
    return out


def _text(payload, error: bool = False) -> dict:
    out = {"content": [{"type": "text", "text": json.dumps(payload)}]}
    if isinstance(payload, dict):
        out["structuredContent"] = payload
    if error:
        out["isError"] = True
    return out


async def call_curated(spec: curated.Tool, args: dict, tab: bool, ctx: curated.Context) -> dict:
    try:
        curated.check(spec, args, ctx.profile)
        refused = paths.person_only_curated(spec.name, args)
        if refused:
            return {"content": [{"type": "text", "text": refused}], "isError": True}
        if paths.headless():
            args = await run_in_threadpool(paths.prepare_curated, spec.name, args)
            refused = await run_in_threadpool(paths.refusal, spec.name, args)
            if refused:
                return {"content": [{"type": "text", "text": refused}], "isError": True}
        if not tab and await run_in_threadpool(curated.needs_consent, spec, args):
            refusal = await consent.permit(ctx.agent, f"run {spec.name} in FormShot")
            if refusal:
                return {"content": [{"type": "text", "text": refusal}], "isError": True}
        reply = await spec.handler(args, ctx)
    except curated.ToolError as error:
        return _text({"message": str(error)}, error=True)
    if reply.image is None:
        return _text(reply.payload)
    return {"content": [{"type": "image", "data": base64.b64encode(reply.image).decode("ascii"), "mimeType": "image/png"},
                        {"type": "text", "text": json.dumps(reply.payload)}], "structuredContent": reply.payload}


async def call_tool(name: str, args: dict, tab: bool, agent: str, ctx: curated.Context | None = None) -> dict:
    if consent.blocked():
        return {"content": [{"type": "text", "text": consent.BLOCKED}], "isError": True}
    spec = curated.TOOLS.get(name)
    if spec is not None:
        return await call_curated(spec, args, tab, ctx or curated.Context("full", agent))
    args, refusal = await consent.outside(agent, name, args, tab)
    if refusal:
        return {"content": [{"type": "text", "text": refusal}], "isError": True}
    try:
        reply = await run_in_threadpool(engine.dispatch_outside, name, args, "mcp")
    except (EngineUnavailable, EngineError) as error:
        return _text({"message": str(error)}, error=True)
    if isinstance(reply, dict) and reply.get("ok") is False:
        failure = reply.get("error") if isinstance(reply.get("error"), dict) else {"message": str(reply.get("error"))}
        return _text({"error": failure.get("code"), "message": failure.get("message")}, error=True)
    result = reply.get("result", reply) if isinstance(reply, dict) and "ok" in reply else reply
    picture = frame_bytes(result)
    if picture is not None and isinstance(result, dict):
        facts = {k: v for k, v in result.items() if k not in ("png_base64", "png", "image")}
        return {"content": [{"type": "image", "data": base64.b64encode(picture).decode("ascii"), "mimeType": "image/png"},
                            {"type": "text", "text": json.dumps(facts)}], "structuredContent": facts}
    return _text(result)


@router.post("/mcp")
async def mcp(request: Request) -> Response:
    if not _local_origin(request.headers.get("origin")):
        return _reply(_err(None, -32600, "Origin not allowed"), 403)
    token = request.headers.get(agent_programs.TOKEN_HEADER)
    if token is not None and not agent_programs.valid(token):
        return _reply(_err(None, -32001, agent_programs.CLOSED_REPLY), 403)
    try:
        msg = json.loads(await request.body())
    except ValueError:
        return _reply(_err(None, -32700, "Parse error"), 400)
    if isinstance(msg, list):
        return _reply(_err(None, -32600, "Batches are not supported"), 400)
    if not isinstance(msg, dict):
        return _reply(_err(None, -32600, "Invalid request"), 400)
    req_id, method, params = msg.get("id"), msg.get("method"), msg.get("params") or {}
    try:
        profile = profiles.choose(request.headers.get(profiles.HEADER), request.query_params.get(profiles.QUERY), token is not None)
    except profiles.UnknownProfile as error:
        return _reply(_err(req_id, -32602, str(error)), 400)
    if req_id is None:
        return Response(status_code=202)
    if not isinstance(params, dict):
        return _reply(_err(req_id, -32602, "params must be an object"), 400)
    meta = params.get("_meta") or {}
    version = meta.get("io.modelcontextprotocol/protocolVersion") or request.headers.get("mcp-protocol-version") or "2025-11-25"
    modern = version == "2026-07-28"
    server = {"name": "formshot", "version": __version__}
    ready = await run_in_threadpool(engine.available)
    if not ready and method in ("tools/list", "tools/call"):
        out = _err(req_id, -32000, (await run_in_threadpool(engine.describe))["reason"])
    elif version not in VERSIONS and method != "initialize":
        out = _err(req_id, -32602, f"Unsupported protocol version {version}; supported: {', '.join(VERSIONS)}")
    elif method == "server/discover":
        out = _ok(req_id, {"supportedVersions": VERSIONS, "capabilities": {"tools": {}, "prompts": {}}, "_meta": {"io.modelcontextprotocol/serverInfo": server}, "instructions": INSTRUCTIONS + GUIDED}, True, cacheable=True)
    elif method == "initialize":
        asked = params.get("protocolVersion")
        out = _ok(req_id, {"protocolVersion": asked if asked in VERSIONS else "2025-11-25", "capabilities": {"tools": {}, "prompts": {}}, "serverInfo": server, "instructions": INSTRUCTIONS + GUIDED}, False)
    elif method == "ping":
        out = _ok(req_id, {}, modern)
    elif method == "prompts/list":
        out = _ok(req_id, {"prompts": []}, modern, cacheable=True)
    elif method == "tools/list":
        try:
            out = _ok(req_id, {"tools": await run_in_threadpool(tools, profile)}, modern, cacheable=True)
        except (EngineUnavailable, EngineError) as error:
            out = _err(req_id, -32000, str(error))
    elif method == "tools/call":
        name, args = params.get("name"), params.get("arguments") or {}
        if token is not None:
            events.publish("agent.activity", tool=name)
        if not isinstance(args, dict):
            out = _err(req_id, -32602, "arguments must be an object")
        elif not isinstance(name, str) or not name:
            out = _err(req_id, -32602, "Name the tool to call")
        else:
            try:
                names = {t["name"] for t in await run_in_threadpool(tools, profile)}
            except (EngineUnavailable, EngineError) as error:
                names, out = None, _err(req_id, -32000, str(error))
            if names is not None:
                agent = str(request.headers.get(AGENT_HEADER) or "")
                ctx = curated.Context(profile, agent)
                began = time.monotonic()
                if name in names:
                    result = await call_tool(name, args, token is not None, agent, ctx)
                    out = _ok(req_id, result, modern)
                else:
                    result = None
                    out = _err(req_id, -32602, f"No tool named {name} in the {profile} MCP profile")
                label = ctx.notes.get("label")
                events.publish("agent.traffic", source="mcp", client=agent or "mcp", name=name, ok=bool(result) and not result.get("isError"),
                               ms=int((time.monotonic() - began) * 1000), **({"label": label} if label else {}))
    else:
        out = _err(req_id, -32601, f"Method not found: {method}")
    return _reply(out)
