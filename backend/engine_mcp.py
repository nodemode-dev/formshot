"""MCP on standard input and output for the packaged engine: the running app answers when there is one, and the engine itself answers what needs no window."""

from __future__ import annotations

import asyncio
import importlib.util
import json
import os
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path

CALL_LIMIT = 900
OPEN_LIMIT = 60
LOOK_LIMIT = 2


def load_bridge(name: str = "mcp_stdio.py"):
    here = Path(__file__).resolve().parent
    places = [Path(getattr(sys, "_MEIPASS", here)) / name, here.parent / "setup" / name]
    path = next((p for p in places if p.is_file()), None)
    if path is None:
        return None
    spec = importlib.util.spec_from_file_location("form_mcp_bridge", path)
    module = importlib.util.module_from_spec(spec)
    sys.modules["form_mcp_bridge"] = module
    spec.loader.exec_module(module)
    return module


def bridge_url(bridge) -> str:
    if hasattr(bridge, "base"):
        return bridge.base().rstrip("/") + "/mcp"
    found = bridge.engine_url() if hasattr(bridge, "engine_url") else bridge.URL
    return found if found.endswith("/mcp") else found.rstrip("/") + "/mcp"


def say(text: str) -> None:
    print(text, file=sys.stderr, flush=True)


class Session:
    def __init__(self, title: str, route, url, headers, open_app=None):
        self.title, self.route, self.url, self.headers, self.open_app = title, route, url, headers, open_app
        self.hello = self.id = self.version = None
        self.joined = ""
        self.inside = None
        self.opened = False
        self.loop = asyncio.new_event_loop()

    def running(self) -> str:
        url = self.url()
        try:
            with urllib.request.urlopen(url.rsplit("/mcp", 1)[0] + "/api/health", timeout=LOOK_LIMIT) as answer:
                return url if answer.status == 200 else ""
        except urllib.error.HTTPError as refused:
            return url if refused.code in (401, 403) else ""
        except (OSError, ValueError):
            return ""

    def post(self, url: str, line: str, session: str | None) -> tuple[str, str | None]:
        headers = {"Content-Type": "application/json", "Accept": "application/json", **self.headers()}
        if self.version:
            headers["MCP-Protocol-Version"] = self.version
        if session:
            headers["Mcp-Session-Id"] = session
        request = urllib.request.Request(url, data=line.encode("utf-8"), method="POST", headers=headers)
        try:
            with urllib.request.urlopen(request, timeout=CALL_LIMIT) as answer:
                return answer.read().decode("utf-8"), answer.headers.get("Mcp-Session-Id")
        except urllib.error.HTTPError as refused:
            return refused.read().decode("utf-8", "replace"), None

    def join(self, url: str) -> None:
        self.id = None
        if self.hello:
            _, self.id = self.post(url, self.hello, None)
            self.post(url, json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}), self.id)
        self.joined = url

    def ask_app(self, line: str, first: bool) -> str | None:
        url = self.running()
        if not url:
            self.joined = ""
            return None
        try:
            if not first and self.joined != url:
                self.join(url)
            body, session = self.post(url, line, None if first else self.id)
        except (OSError, ValueError):
            self.joined = ""
            return None
        if first:
            self.id, self.joined = session, url
        return body

    def ask_inside(self, line: str) -> str:
        if self.inside is None:
            route = self.route()
            if hasattr(route, "routes") and not hasattr(route, "openapi"):
                from fastapi import FastAPI

                self.inside = FastAPI()
                self.inside.include_router(route)
            else:
                self.inside = route
        body = line.encode("utf-8")
        sent, out = [], bytearray()
        headers = {"host": "127.0.0.1", "content-type": "application/json", "accept": "application/json", "content-length": str(len(body))}
        if self.version:
            headers["mcp-protocol-version"] = self.version
        scope = {
            "type": "http", "asgi": {"version": "3.0"}, "http_version": "1.1", "method": "POST", "scheme": "http", "path": "/mcp", "raw_path": b"/mcp",
            "query_string": b"", "root_path": "", "client": ("127.0.0.1", 0), "server": ("127.0.0.1", 0), "state": {},
            "headers": [(k.encode(), v.encode()) for k, v in headers.items()],
        }

        async def receive():
            if sent:
                await asyncio.sleep(CALL_LIMIT)
            sent.append(1)
            return {"type": "http.request", "body": body, "more_body": False}

        async def send(message):
            if message["type"] == "http.response.body":
                out.extend(message.get("body") or b"")

        self.loop.run_until_complete(self.inside(scope, receive, send))
        return out.decode("utf-8")

    def bring_up(self) -> bool:
        if self.opened or self.open_app is None or os.environ.get("FORMAI_MCP_NO_OPEN") == "1":
            return False
        self.opened = True
        if not self.open_app():
            return False
        say(f"{self.title}: opening the app, a tool needs it")
        limit = time.monotonic() + OPEN_LIMIT
        while time.monotonic() < limit:
            if self.running():
                return True
            time.sleep(0.5)
        return False

    def reply(self, line: str) -> str | None:
        try:
            message = json.loads(line)
        except ValueError:
            return json.dumps({"jsonrpc": "2.0", "id": None, "error": {"code": -32700, "message": "Parse error"}})
        if not isinstance(message, dict):
            return json.dumps({"jsonrpc": "2.0", "id": None, "error": {"code": -32600, "message": "Batches are not supported"}})
        method, number = message.get("method"), message.get("id")
        if method == "initialize":
            self.hello, self.version = line, None
        body = self.ask_app(line, method == "initialize")
        if body is None and method == "tools/call":
            body = self.ask_app(line, False) if self.bring_up() else None
            if body is None:
                text = f"{self.title} is not open, and this tool needs its window. Open {self.title}, then try again."
                body = json.dumps({"jsonrpc": "2.0", "id": number, "result": {"content": [{"type": "text", "text": text}], "isError": True}})
        elif body is None and number is not None:
            body = self.ask_inside(line)
        if method == "initialize" and body:
            try:
                self.version = json.loads(body)["result"]["protocolVersion"]
            except (ValueError, KeyError, TypeError):
                pass
        return (body or "").replace("\n", " ").strip() or None if number is not None else None


def beside(startup):
    program = Path(sys.executable)

    def image() -> Path | None:
        """The AppImage this engine runs from: an app opened from inside the mount would lose its files when this engine leaves."""
        kept, inside = os.environ.get("APPIMAGE", ""), os.environ.get("APPDIR", "")
        if not kept or not inside or not os.path.isfile(kept):
            return None
        return Path(kept) if os.path.realpath(inside) in map(str, program.resolve().parents) else None

    def open_app() -> bool:
        app = (image() or startup.app_beside(program)) if getattr(sys, "frozen", False) else None
        return app is not None and startup.open_app(app)

    return open_app


def serve(title: str, route, startup=None, bridge="mcp_stdio.py", url=None, headers=None) -> int:
    module = load_bridge(bridge) if url is None else None
    if url is None and module is None:
        say(f"{title}: {bridge} is not packed beside this engine")
        return 1
    session = Session(title, route, url or (lambda: bridge_url(module)), headers or getattr(module, "agent_headers", dict), beside(startup) if startup else None)
    for stream in (sys.stdin, sys.stdout):
        if hasattr(stream, "reconfigure"):
            stream.reconfigure(encoding="utf-8")
    protocol, sys.stdout = sys.stdout, sys.stderr
    for line in sys.stdin:
        answer = session.reply(line.strip()) if line.strip() else None
        if answer:
            protocol.write(answer + "\n")
            protocol.flush()
    return 0
