"""The real service on a loopback port with the real engine, as an outside agent meets it: headless, over /mcp."""
import base64
import json
import os
import shutil
import socket
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

import pytest

from conftest import BACKEND, REPO, engine_program

ENGINE = engine_program()
pytestmark = pytest.mark.skipif(ENGINE is None, reason="formshot-engine is not built (cargo build --release -p fsh-cli in native/)")
DEMOS = sorted(p.parent.name for p in (REPO / "assets" / "demos").glob("*/project.fshot"))
HINTS = ("readOnlyHint", "destructiveHint", "idempotentHint", "openWorldHint")
ALL_PROFILES = {"agents.mcp_profile": "full"}
OPENER = urllib.request.build_opener(urllib.request.ProxyHandler({}))


class Service:
    def __init__(self, root: Path):
        self.root = root
        self.home, self.data, self.projects, self.temp, self.outside = (root / n for n in ("home", "data", "projects", "temp", "outside"))
        for folder in (self.home, self.data, self.projects, self.temp, self.outside):
            folder.mkdir(parents=True, exist_ok=True)
        with socket.socket() as s:
            s.bind(("127.0.0.1", 0))
            self.port = s.getsockname()[1]
        self.url = f"http://127.0.0.1:{self.port}"
        env = {k: v for k, v in os.environ.items() if not k.startswith(("FORMSHOT_", "FSH_"))}
        env.update({"FORMSHOT_HEADLESS": "1", "FORMSHOT_PORT": str(self.port), "FORMSHOT_HOME": str(self.home), "FORMSHOT_DATA": str(self.data),
                    "FORMSHOT_PROJECTS": str(self.projects), "FORMSHOT_ENGINE": str(ENGINE), "FORMSHOT_SCRIPTING": "0",
                    "TMPDIR": str(self.temp), "TEMP": str(self.temp), "TMP": str(self.temp)})
        self.settings({})
        self.log = open(root / "service.log", "wb")
        self.process = subprocess.Popen([sys.executable, "-m", "uvicorn", "app.main:app", "--host", "127.0.0.1", "--port", str(self.port)],
                                        cwd=BACKEND, env=env, stdout=self.log, stderr=subprocess.STDOUT)
        deadline = time.monotonic() + 90
        while time.monotonic() < deadline:
            if self.process.poll() is not None:
                raise RuntimeError("the service stopped at start:\n" + (root / "service.log").read_text(errors="replace"))
            try:
                if self.get("/api/health")[0] == 200:
                    break
            except OSError:
                pass
            time.sleep(0.3)
        else:
            raise RuntimeError("the service did not answer /api/health within 90 s")
        self.next_id = 0

    def stop(self):
        self.process.terminate()
        try:
            self.process.wait(20)
        except subprocess.TimeoutExpired:
            self.process.kill()
        self.log.close()

    def agent_key(self) -> dict:
        key = self.data / "mcp-agent.key"
        return {"Authorization": f"Bearer {key.read_text(encoding='utf-8').strip()}"} if key.is_file() else {}

    def request(self, method: str, path: str, body: bytes | None = None, headers: dict | None = None, keyed: bool = True) -> tuple[int, bytes]:
        sent = {"Content-Type": "application/json", **(self.agent_key() if keyed and path == "/mcp" else {}), **(headers or {})}
        req = urllib.request.Request(self.url + path, data=body, method=method, headers=sent)
        try:
            with OPENER.open(req, timeout=300) as r:
                return r.status, r.read()
        except urllib.error.HTTPError as error:
            return error.code, error.read()

    def get(self, path: str, headers: dict | None = None):
        return self.request("GET", path, None, headers)

    def rpc(self, method: str, params: dict | None = None, profile: str | None = "full", headers: dict | None = None) -> dict:
        self.next_id += 1
        extra = {**({"x-formshot-mcp-profile": profile} if profile else {}), **(headers or {})}
        status, raw = self.request("POST", "/mcp", json.dumps({"jsonrpc": "2.0", "id": self.next_id, "method": method, "params": params or {}}).encode(), extra)
        assert status == 200, f"{method} answered HTTP {status}: {raw[:300]!r}"
        reply = json.loads(raw)
        assert reply.get("id") == self.next_id
        return reply

    def call(self, tool: str, args: dict | None = None, profile: str | None = "full") -> dict:
        reply = self.rpc("tools/call", {"name": tool, "arguments": args or {}}, profile)
        assert "result" in reply, f"{tool} answered {reply}"
        return reply["result"]

    def ok(self, tool: str, args: dict | None = None, profile: str | None = "full") -> dict:
        result = self.call(tool, args, profile)
        assert not result.get("isError"), f"{tool} {args} failed: {result['content'][0].get('text')}"
        return result

    def scene(self) -> dict:
        return self.ok("formshot_scene")["structuredContent"]

    def settings(self, values: dict):
        (self.data / "settings.json").write_text(json.dumps({**ALL_PROFILES, **values}), encoding="utf-8")

    def open_demo(self, name: str) -> Path:
        target = self.projects / f"{name}.fshot"
        shutil.copyfile(REPO / "assets" / "demos" / name / "project.fshot", target)
        self.ok("formshot_open", {"path": str(target)})
        return target


@pytest.fixture(scope="module")
def service(tmp_path_factory):
    live = Service(tmp_path_factory.mktemp("live"))
    yield live
    live.stop()


@pytest.fixture
def fresh(service):
    service.settings({})
    service.ok("formshot_run", {"name": "file.new", "args": {"template": "spheres"}})
    return service


def parts(scene: dict) -> list[str]:
    return [str(n["id"]) for n in scene["nodes"] if n.get("kind") == "part"]


def text(result: dict) -> str:
    return " ".join(c.get("text", "") for c in result.get("content", []))


def test_initialize_announces_the_service_and_its_version(service):
    reply = service.rpc("initialize", {"protocolVersion": "2025-11-25", "capabilities": {}, "clientInfo": {"name": "pytest", "version": "1"}})
    info = reply["result"]
    from app import __version__
    assert info["serverInfo"] == {"name": "formshot", "version": __version__}
    assert info["protocolVersion"] == "2025-11-25"
    assert "tools" in info["capabilities"]


@pytest.mark.parametrize("profile", ["full", "standard", "restricted"])
def test_every_listed_tool_has_a_unique_name_a_schema_and_four_boolean_hints(service, profile):
    tools = service.rpc("tools/list", profile=profile)["result"]["tools"]
    names = [t["name"] for t in tools]
    assert len(names) == len(set(names)), "a tool is listed twice"
    for tool in tools:
        assert tool["inputSchema"].get("type") == "object", tool["name"]
        for key in HINTS:
            assert isinstance(tool["annotations"].get(key), bool), f"{profile}: {tool['name']} has no boolean {key}"
        assert not (tool["annotations"]["readOnlyHint"] and tool["annotations"]["destructiveHint"]), tool["name"]
    curated = [n for n in names if n.startswith("formshot_")]
    assert len(curated) == {"full": 25, "standard": 25, "restricted": 21}[profile]
    dotted = [t for t in tools if not t["name"].startswith("formshot_")]
    if profile != "full":
        assert all(t["annotations"]["readOnlyHint"] for t in dotted), "a changing engine command is listed outside the full profile"
    else:
        assert any(t["name"] == "file.save" and t["annotations"]["destructiveHint"] for t in dotted)


def test_a_tool_outside_the_profile_cannot_be_called(service):
    reply = service.rpc("tools/call", {"name": "formshot_run", "arguments": {"name": "scene.summary"}}, profile="restricted")
    assert reply["error"]["code"] == -32602
    reply = service.rpc("tools/call", {"name": "scene.remove", "arguments": {"ids": [1]}}, profile="standard")
    assert reply["error"]["code"] == -32602


def test_an_unknown_profile_or_protocol_is_refused(service):
    status, raw = service.request("POST", "/mcp", json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/list"}).encode(), {"x-formshot-mcp-profile": "root"})
    assert status == 400 and json.loads(raw)["error"]["code"] == -32602
    reply = service.rpc("tools/list", {"_meta": {"io.modelcontextprotocol/protocolVersion": "1999-01-01"}})
    assert reply["error"]["code"] == -32602


@pytest.mark.parametrize("headers", [{"Origin": "http://evil.example"}, {"Host": "evil.example"}, {"Origin": "null"}])
def test_requests_from_web_pages_or_rebound_names_are_refused(service, headers):
    status, _ = service.request("POST", "/mcp", json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/list"}).encode(), headers)
    assert status == 403


def test_mcp_without_the_agent_key_is_refused(service):
    body = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/list"}).encode()
    assert service.request("POST", "/mcp", body, keyed=False)[0] == 403
    assert service.request("POST", "/mcp", body, {"Authorization": "Bearer not-the-key"}, keyed=False)[0] == 403
    assert service.request("POST", "/mcp", body, {"x-formshot-agent": "claude"}, keyed=False)[0] == 403


def test_reads_need_the_window_even_headless(service):
    assert service.get("/api/settings")[0] == 403
    assert service.get("/api/commands")[0] == 403
    assert service.get("/api/health")[0] == 200


def test_a_headless_service_never_hands_out_the_window_key(service):
    status, _ = service.request("POST", "/api/window/key", b"{}")
    assert status == 404


@pytest.mark.parametrize("demo", DEMOS)
def test_every_shipped_demo_opens_with_parts_materials_and_cameras(service, demo):
    service.settings({})
    service.open_demo(demo)
    scene = service.scene()
    assert scene["counts"]["parts"] > 0, f"{demo} opened with no parts"
    assert scene["materials"], f"{demo} opened with no materials"
    assert scene["cameras"], f"{demo} opened with no camera"
    assert all(abs(v) < 1e6 for v in scene["bounds"]["min"] + scene["bounds"]["max"]), f"{demo} has absurd bounds"


def test_a_failing_batch_is_undone_completely_and_names_the_failing_command(fresh):
    before = fresh.scene()
    a, b = parts(before)[:2]
    result = fresh.call("formshot_batch", {"label": "Half", "commands": [
        {"name": "scene.rename", "args": {"id": int(a), "name": "Renamed"}},
        {"name": "scene.set_part_colour", "args": {"ids": [int(b)], "colour": [0.9, 0.1, 0.1]}},
        {"name": "scene.remove", "args": {"ids": [999999]}},
        {"name": "scene.rename", "args": {"id": int(b), "name": "Never"}},
    ]})
    assert result.get("isError")
    assert "commands[2]" in text(result) and "undone" in text(result)
    after = fresh.scene()
    assert after["nodes"] == before["nodes"], "a failed batch left changes in the scene"
    assert after["materials"] == before["materials"]
    assert after["history"] == before["history"], "a failed batch left an undo step"


def test_a_batch_is_one_undo_step(fresh):
    before = fresh.scene()
    a, b = parts(before)[:2]
    fresh.ok("formshot_batch", {"label": "Rename both", "commands": [
        {"name": "scene.rename", "args": {"id": int(a), "name": "One"}},
        {"name": "scene.rename", "args": {"id": int(b), "name": "Two"}},
    ]})
    names = {str(n["id"]): n["name"] for n in fresh.scene()["nodes"]}
    assert (names[a], names[b]) == ("One", "Two")
    fresh.ok("formshot_undo")
    assert fresh.scene()["nodes"] == before["nodes"]


def test_library_apply_with_a_tint_is_one_step_that_undo_reverses(fresh):
    before = fresh.scene()
    a = parts(before)[0]
    found = fresh.ok("formshot_library_search", {"query": "plastic", "limit": 1})["structuredContent"]["presets"]
    assert found, "the library has no plastic preset"
    applied = fresh.ok("formshot_library_apply", {"id": found[0]["id"], "nodes": [a], "colour": "#1f4e8c"})["structuredContent"]
    assert applied["colour"] == pytest.approx(curated_tint("#1f4e8c"), abs=1e-6)
    changed = fresh.scene()
    assert changed["nodes"] != before["nodes"] or changed["materials"] != before["materials"]
    fresh.ok("formshot_undo")
    after = fresh.scene()
    assert after["nodes"] == before["nodes"] and after["materials"] == before["materials"]


def curated_tint(value):
    from app.mcptools import curated
    return curated.to_acescg(value)


def test_look_returns_a_real_png_of_the_size_asked_and_changes_nothing(fresh):
    before = fresh.scene()
    result = fresh.ok("formshot_look", {"size": 96, "samples": 1})
    image = next(c for c in result["content"] if c["type"] == "image")
    data = base64.b64decode(image["data"])
    assert image["mimeType"] == "image/png" and data[:8] == b"\x89PNG\r\n\x1a\n"
    width, height = int.from_bytes(data[16:20], "big"), int.from_bytes(data[20:24], "big")
    assert max(width, height) == 96 and (width, height) == (result["structuredContent"]["width"], result["structuredContent"]["height"])
    after = fresh.scene()
    assert after["nodes"] == before["nodes"] and after["history"] == before["history"]


def test_render_writes_into_the_agent_output_folder_by_default(fresh):
    result = fresh.ok("formshot_render", {"width": 32, "height": 24, "samples": 1, "timeout": 300})
    files = [Path(f) for f in result["structuredContent"]["files"]]
    assert files and all(f.is_file() and f.stat().st_size > 0 for f in files)
    assert all(f.parent == fresh.home / ".formshot" / "agent-output" for f in files)


@pytest.mark.parametrize("tool, args", [
    ("formshot_render", {"path": "OUTSIDE/r.png", "width": 16, "height": 16, "samples": 1}),
    ("formshot_save_as", {"path": "OUTSIDE/p.fshot"}),
    ("formshot_export", {"kind": "model", "path": "OUTSIDE/m.glb"}),
    ("formshot_run", {"name": "render.still", "args": {"path": "OUTSIDE/s.png", "width": 8, "height": 8, "samples": 1}}),
    ("formshot_batch", {"label": "x", "commands": [{"name": "file.save", "args": {"path": "OUTSIDE/b.fshot"}}]}),
    ("formshot_open", {"path": "OUTSIDE/../outside/nothing.fshot"}),
])
def test_a_headless_agent_cannot_touch_files_outside_its_folders(fresh, tool, args):
    concrete = json.loads(json.dumps(args).replace("OUTSIDE", str(fresh.outside)))
    result = fresh.call(tool, concrete)
    assert result.get("isError"), f"{tool} wrote outside the allowed folders"
    assert "refused" in text(result) or "outside" in text(result)
    assert list(fresh.outside.iterdir()) == [], f"{tool} left a file outside the allowed folders"


def test_a_relative_path_or_a_symlink_out_is_refused(fresh):
    assert fresh.call("formshot_save_as", {"path": "p.fshot"}).get("isError")
    door = fresh.projects / "door"
    if not door.exists():
        door.symlink_to(fresh.outside, target_is_directory=True)
    assert fresh.call("formshot_save_as", {"path": str(door / "p.fshot")}).get("isError")
    assert list(fresh.outside.iterdir()) == []


def test_save_as_and_open_round_trip_through_the_service(fresh):
    a = parts(fresh.scene())[0]
    fresh.ok("formshot_run", {"name": "scene.rename", "args": {"id": int(a), "name": "Round trip"}})
    target = fresh.projects / "roundtrip.fshot"
    fresh.ok("formshot_save_as", {"path": str(target)})
    saved = fresh.scene()
    fresh.ok("formshot_run", {"name": "file.new", "args": {"template": "empty"}})
    fresh.ok("formshot_open", {"path": str(target)})
    reopened = fresh.scene()
    assert reopened["nodes"] == saved["nodes"]
    assert reopened["materials"] == saved["materials"]
    assert reopened["document"]["path"] == str(target)


def test_the_farm_token_stays_with_the_person(fresh):
    for args in ({"action": "export", "path": str(fresh.projects / "t.txt")}, {"action": "create"}):
        result = fresh.call("formshot_run", {"name": "farm.token", "args": args})
        assert result.get("isError") and "only the person" in text(result)
    assert not (fresh.projects / "t.txt").exists()


def test_headless_refuse_blocks_changes_but_not_reading(fresh):
    a = parts(fresh.scene())[0]
    fresh.settings({"agents.headless": "refuse"})
    try:
        refused = fresh.call("formshot_run", {"name": "scene.rename", "args": {"id": int(a), "name": "No"}})
        assert refused.get("isError") and "refuse" in text(refused)
        assert fresh.call("formshot_select", {"ids": [a]}).get("isError")
        assert not fresh.call("formshot_scene").get("isError")
        assert not fresh.call("formshot_look", {"size": 64, "samples": 1}).get("isError")
    finally:
        fresh.settings({})
    names = {str(n["id"]): n["name"] for n in fresh.scene()["nodes"]}
    assert names[a] != "No"


def test_blocked_refuses_every_tool_even_reading(fresh):
    fresh.settings({"agents": "blocked"})
    try:
        for tool in ("formshot_scene", "formshot_guide", "formshot_run"):
            result = fresh.call(tool, {"name": "scene.summary"} if tool == "formshot_run" else {})
            assert result.get("isError") and "blocked" in text(result), tool
    finally:
        fresh.settings({})


def test_wrong_arguments_are_tool_errors_and_the_service_keeps_working(fresh):
    for tool, args in (("formshot_nodes", {"limit": "many"}), ("formshot_nodes", {"bogus": 1}), ("formshot_library_apply", {"nodes": [1]}),
                       ("formshot_camera_set", {}), ("formshot_run", {"name": "scene.explode"}), ("formshot_materials", {"key": "abc"})):
        result = fresh.call(tool, args)
        assert result.get("isError"), f"{tool} {args} did not fail"
    assert fresh.scene()["counts"]["parts"] > 0
    assert fresh.get("/api/health")[0] == 200


def test_the_stdio_bridge_reaches_the_live_service(service):
    env = {k: v for k, v in os.environ.items() if not k.startswith(("FORMSHOT_", "FSH_"))}
    env.update({"FORMSHOT_PORT": str(service.port), "FORMSHOT_DATA": str(service.data), "FORMSHOT_MCP_AUTOSTART": "0", "FORMSHOT_MCP_PROFILE": "standard"})
    lines = [json.dumps({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-11-25", "capabilities": {}}}),
             json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}),
             json.dumps({"jsonrpc": "2.0", "id": 2, "method": "tools/list"}),
             json.dumps({"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": {"name": "formshot_scene", "arguments": {}}})]
    done = subprocess.run([sys.executable, "-I", str(REPO / "mcp" / "server.py")], input="\n".join(lines) + "\n", capture_output=True, text=True, env=env, timeout=120)
    replies = [json.loads(line) for line in done.stdout.splitlines() if line.strip()]
    assert [r["id"] for r in replies] == [1, 2, 3], done.stderr
    assert replies[0]["result"]["serverInfo"]["name"] == "formshot"
    assert len(replies[1]["result"]["tools"]) > 25
    assert not replies[2]["result"].get("isError")
