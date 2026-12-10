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
SIGNED_READS = ["/api/library/thumbnail/materials/metal/steel.json", "/api/exchange/exports/e1/download",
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


def signed(path: str, exp: int | None = None, sign_as: str | None = None, query: str = "", key: bytes | None = None) -> tuple[str, str]:
    import base64
    import hashlib
    import hmac
    import time
    from urllib.parse import parse_qsl

    exp = int(time.time()) + 300 if exp is None else exp
    pairs = sorted([k, v] for k, v in parse_qsl(query, keep_blank_values=True) if k not in ("fsx", "fss"))
    message = f"{exp}\n{sign_as or path}\n{json.dumps(pairs, ensure_ascii=False, separators=(',', ':'))}"
    signing = key if key is not None else window_key.SIGNING_KEY
    sig = base64.urlsafe_b64encode(hmac.new(signing, message.encode(), hashlib.sha256).digest()).decode().rstrip("=")
    return path, f"{query + '&' if query else ''}fsx={exp}&fss={sig}"


@pytest.mark.parametrize("path", SENSITIVE_READS)
def test_the_window_key_opens_reads_and_a_signature_does_not(path):
    assert call(path, headers={window_key.HEADER: window_key.KEY}) == 200
    p, q = signed(path)
    assert call(p, query=q) == 403


@pytest.mark.parametrize("path", SIGNED_READS)
def test_a_signed_url_opens_pictures_and_downloads(path):
    p, q = signed(path)
    assert call(p, query=q) == 200
    assert call(path) == 403


def test_a_signature_is_bound_to_its_path():
    p, q = signed(SIGNED_READS[0], sign_as=SIGNED_READS[1])
    assert call(p, query=q) == 403


def test_a_signed_url_expires_and_cannot_be_long_lived():
    import time

    now = int(time.time())
    p, q = signed(SIGNED_READS[0], exp=now - 1)
    assert call(p, query=q) == 403
    p, q = signed(SIGNED_READS[0], exp=now + window_key.SIGNED_MAX + 60)
    assert call(p, query=q) == 403


def test_a_signed_url_never_opens_a_write():
    p, q = signed(SIGNED_READS[0])
    assert call(p, "POST", query=q) == 403


def test_the_window_has_no_cookie_any_more():
    assert not hasattr(window_key, "new_cookie")
    assert call(SIGNED_READS[0], headers={"cookie": "formshot-window-8123=x", "sec-fetch-site": "same-origin", "host": "127.0.0.1:8123"}) == 403


def test_the_server_signature_matches_the_window():
    p, q = signed("/api/projects/p1/thumb", exp=1700000000, query="v=2&a=1")
    assert q.endswith("fss=" + window_key.sign("/api/projects/p1/thumb", 1700000000, "v=2&a=1"))


def test_the_saved_session_cannot_sign_urls(tmp_path, monkeypatch):
    monkeypatch.setattr(window_key, "_SESSION", {"path": tmp_path / window_key.SESSION_FILE})
    monkeypatch.setattr(window_key, "STATE", {"claimed": True, "secondClaim": False})
    monkeypatch.setattr(window_key, "_CLAIM_GIVEN", "sign-claim-code-0123456789")
    monkeypatch.setattr(window_key, "CLAIM_CODE", "sign-claim-code-0123456789")
    window_key._save()
    record = json.loads((tmp_path / window_key.SESSION_FILE).read_text())
    for value in record.values():
        p, q = signed(SIGNED_READS[0], key=bytes.fromhex(value))
        assert call(p, query=q) == 403


def test_the_signing_key_is_given_only_to_the_window():
    import base64

    from starlette.requests import Request

    assert call("/api/window/signing-key", "POST") == 403
    scope = {"type": "http", "method": "POST", "path": "/api/window/signing-key", "query_string": b"",
             "headers": [(window_key.HEADER.encode(), window_key.KEY.encode())], "server": ("127.0.0.1", PORT)}
    key = base64.urlsafe_b64decode(window_key.window_signing_key(Request(scope))["key"] + "==")
    p, q = signed(SIGNED_READS[0], key=key)
    assert call(p, query=q) == 200


def test_a_signature_with_odd_characters_is_refused_not_an_error():
    import time

    assert call(SIGNED_READS[0], query=f"fsx={int(time.time()) + 300}&fss=%C3%A9") == 403


def test_the_query_is_signed_too():
    p, q = signed("/api/exchange/exports/e1/download", query="path=a.glb")
    assert call(p, query=q) == 200
    assert call(p, query=q.replace("path=a.glb", "path=b.glb")) == 403
    assert call(p, query=q + "&all=1") == 403


def test_the_access_log_never_shows_a_signature():
    import logging

    record = logging.LogRecord("uvicorn.access", logging.INFO, "", 0, '%s - "%s %s HTTP/%s" %d', ("127.0.0.1:1", "GET", "/api/projects/p1/thumb?fsx=1&fss=SECRETSIG", "1.1", 200), None)
    window_key.HideSignatures().filter(record)
    assert "SECRETSIG" not in record.getMessage()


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
