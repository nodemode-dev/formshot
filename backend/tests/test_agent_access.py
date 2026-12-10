import asyncio
import importlib.util
import json
import os
import stat
import sys

import pytest

from app import window_key
from conftest import REPO

PORT = 8123
COOKIE_READS = ["/api/library/thumbnail/materials/metal/steel.json", "/api/exchange/exports/e1/download",
                "/api/projects/p1/thumb", "/api/project-templates/demo/d1/thumb"]
SENSITIVE_READS = ["/api/commands", "/api/settings", "/api/agent/consent", "/api/library/index", "/api/handoff/offers", "/api/project-templates"]


def call(path: str, method: str = "GET", headers: dict | None = None, query: str = "", port: int = PORT) -> int:
    from app import window_key as wk

    seen: dict = {}

    async def inner(scope, receive, send):
        seen["caller"] = scope.get("formshot_caller")
        await send({"type": "http.response.start", "status": 200, "headers": []})
        await send({"type": "http.response.body", "body": b""})

    async def receive():
        return {"type": "http.request", "body": b"", "more_body": False}

    async def send(message):
        if message["type"] == "http.response.start":
            seen["status"] = message["status"]

    raw = [(k.lower().encode("latin-1"), v.encode("latin-1")) for k, v in (headers or {}).items()]
    scope = {"type": "http", "method": method, "path": path, "headers": raw, "query_string": query.encode(), "server": ("127.0.0.1", port)}
    asyncio.run(wk.WindowKeyGuard(inner)(scope, receive, send))
    return seen["status"]


@pytest.fixture
def agent_token(scratch):
    from app import agent_key

    agent_key.issue(scratch["data"])
    yield agent_key.read(scratch["data"])
    agent_key.withdraw()


@pytest.mark.parametrize("path", SENSITIVE_READS)
def test_reads_need_the_window(path):
    assert call(path) == 403


def cookie_headers(value: str, site: str | None = "same-origin", host: str = f"127.0.0.1:{PORT}", port: int = PORT) -> dict:
    out = {"cookie": f"{window_key.cookie_name(port)}={value}", "host": host}
    return {**out, "sec-fetch-site": site} if site is not None else out


@pytest.mark.parametrize("path", SENSITIVE_READS)
def test_the_window_key_opens_reads_and_the_cookie_does_not(path):
    assert call(path, headers={window_key.HEADER: window_key.KEY}) == 200
    assert call(path, headers=cookie_headers(window_key.new_cookie())) == 403


@pytest.mark.parametrize("path", COOKIE_READS)
def test_the_cookie_opens_pictures_and_downloads(path):
    assert call(path, headers=cookie_headers(window_key.new_cookie())) == 200
    assert call(path, headers=cookie_headers(window_key.new_cookie(), site="none")) == 200


@pytest.mark.parametrize("site", [None, "same-site", "cross-site"])
def test_the_cookie_needs_a_same_origin_request(site):
    assert call(COOKIE_READS[0], headers=cookie_headers(window_key.new_cookie(), site=site)) == 403


def test_the_cookie_name_belongs_to_this_service_port():
    value = window_key.new_cookie()
    assert call(COOKIE_READS[0], headers=cookie_headers(value, port=PORT + 1)) == 403
    assert call(COOKIE_READS[0], headers={**cookie_headers(value), "cookie": f"{window_key.COOKIE}={value}"}) == 403


@pytest.mark.parametrize("host", ["formshot.example:8123", "192.168.1.5:8123", ""])
def test_the_cookie_needs_a_loopback_host(host):
    assert call(COOKIE_READS[0], headers=cookie_headers(window_key.new_cookie(), host=host)) == 403


def test_the_cookie_needs_a_loopback_origin():
    headers = {**cookie_headers(window_key.new_cookie()), "origin": "http://evil.example"}
    assert call(COOKIE_READS[0], headers=headers) == 403


def test_the_cookie_is_scoped_to_the_api_path_and_this_port():
    from starlette.requests import Request

    scope = {"type": "http", "method": "POST", "path": "/api/window/cookie", "query_string": b"",
             "headers": [(window_key.HEADER.encode(), window_key.KEY.encode())], "server": ("127.0.0.1", PORT)}
    set_cookie = window_key.window_cookie(Request(scope)).headers["set-cookie"]
    assert set_cookie.startswith(f"{window_key.cookie_name(PORT)}=") and "Path=/api/" in set_cookie


def test_a_new_cookie_retires_the_old_one():
    old = window_key.new_cookie()
    window_key.new_cookie()
    assert call(COOKIE_READS[0], headers=cookie_headers(old)) == 403


def test_the_cookie_never_opens_a_write():
    value = window_key.new_cookie()
    assert call(COOKIE_READS[0], "POST", headers=cookie_headers(value)) == 403


def test_a_stream_ticket_still_opens_its_read():
    ticket = window_key.ticket()
    assert call("/api/events", query=f"ticket={ticket}") == 200
    assert call("/api/events", query="ticket=made-up") == 403


def test_health_the_claim_route_and_the_window_page_stay_open():
    assert call("/api/health") == 200
    assert call("/api/window/key") == 200
    assert call("/api/window/key", "POST") == 200
    assert call("/") == 200
    assert call("/assets/app.js") == 200


@pytest.mark.parametrize("path", ["/mcp", "/api/agent"])
def test_the_agent_paths_need_a_key(path, agent_token):
    assert call(path, "POST") == 403
    assert call(path, "POST", headers={"x-formshot-agent": "claude"}) == 403
    assert call(path, "POST", headers={"authorization": "Bearer not-the-key"}) == 403
    assert call(path, "POST", headers={"authorization": f"Bearer {agent_token}"}) == 200
    assert call(path, "POST", headers={window_key.HEADER: window_key.KEY}) == 200


def test_an_agent_tab_token_opens_the_agent_paths_only():
    from app.agent import agent_programs

    tab = agent_programs.issue()
    try:
        assert call("/mcp", "POST", headers={agent_programs.TOKEN_HEADER: tab}) == 200
        assert call("/mcp", "POST", headers={agent_programs.TOKEN_HEADER: "forged"}) == 403
        assert call("/api/settings", headers={agent_programs.TOKEN_HEADER: tab}) == 403
    finally:
        agent_programs.revoke(tab)


def test_the_agent_key_opens_nothing_but_the_agent_paths(agent_token):
    bearer = {"authorization": f"Bearer {agent_token}"}
    for path in SENSITIVE_READS:
        assert call(path, headers=bearer) == 403
    assert call("/api/settings", "POST", headers=bearer) == 403
    assert call("/api/window/ticket", "POST", headers=bearer) == 403
    assert call("/api/window/cookie", "POST", headers=bearer) == 403
    assert call("/api/agent/consent/q1", "POST", headers=bearer) == 403


def test_the_agent_key_is_a_private_file_and_kept_only_as_a_hash(scratch):
    from app import agent_key

    path = agent_key.issue(scratch["data"])
    try:
        token = path.read_text(encoding="utf-8").strip()
        if os.name != "nt":
            assert stat.S_IMODE(os.stat(path).st_mode) == 0o600
        assert agent_key.valid(token) and not agent_key.valid(token + "x")
        assert token not in json.dumps({k: str(v) for k, v in agent_key._STATE.items()})
    finally:
        agent_key.withdraw()
    assert not path.exists()


def test_withdraw_leaves_a_key_another_service_wrote(scratch):
    from app import agent_key

    path = agent_key.issue(scratch["data"])
    path.write_text("someone-else\n", encoding="utf-8")
    agent_key.withdraw()
    assert path.read_text(encoding="utf-8") == "someone-else\n"


def test_the_stdio_bridge_sends_the_agent_key(scratch, monkeypatch):
    monkeypatch.setenv("FORMSHOT_DATA", str(scratch["data"]))
    (scratch["data"] / "mcp-agent.key").write_text("bridge-token\n", encoding="utf-8")
    spec = importlib.util.spec_from_file_location("formshot_mcp_server_test", REPO / "mcp" / "server.py")
    server = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = server
    spec.loader.exec_module(server)
    assert server.agent_headers() == {"Authorization": "Bearer bridge-token"}
    (scratch["data"] / "mcp-agent.key").unlink()
    assert server.agent_headers() == {}
