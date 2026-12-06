import asyncio

import pytest

from app.agent import config
from app.local_guard import LocalGuard
from app.routers.mcp import _local_origin


def call(headers: dict, kind: str = "http"):
    reached, sent = [], []

    async def app(scope, receive, send):
        reached.append(scope)

    async def receive():
        return {"type": "http.request", "body": b""}

    async def send(message):
        sent.append(message)

    guard = LocalGuard(app, config.window_origins())
    scope = {"type": kind, "headers": [(k.encode("latin-1"), v.encode("latin-1")) for k, v in headers.items()]}
    asyncio.run(guard(scope, receive, send))
    return bool(reached), sent


def refused(sent) -> bool:
    return any(m.get("type") == "http.response.start" and m.get("status") == 403 for m in sent) or \
        any(m.get("type") == "websocket.close" and m.get("code") == 4403 for m in sent)


@pytest.mark.parametrize("headers", [
    {"host": "127.0.0.1:8300"},
    {"host": "localhost:8300"},
    {"host": "[::1]:8300"},
    {"host": "127.0.0.1:8300", "origin": "http://127.0.0.1:8300"},
    {"host": "127.0.0.1:8300", "origin": "http://localhost:5300"},
    {"host": "127.0.0.1:8300", "origin": "tauri://localhost"},
    {"host": "127.0.0.1:8300", "sec-fetch-site": "same-origin"},
])
def test_this_computers_window_and_agents_get_through(headers):
    passed, sent = call(headers)
    assert passed and not refused(sent)


@pytest.mark.parametrize("headers", [
    {"host": "evil.example:8300"},
    {"host": "127.0.0.1.evil.example:8300"},
    {"host": "192.168.1.20:8300"},
    {"host": ""},
    {},
])
def test_a_rebound_or_foreign_host_name_is_refused(headers):
    passed, sent = call(headers)
    assert not passed and refused(sent)


@pytest.mark.parametrize("origin", [
    "http://evil.example",
    "https://127.0.0.1:8300",
    "http://127.0.0.1:9999",
    "http://localhost.evil.example:5300",
    "null",
    "file://",
])
def test_a_web_page_from_elsewhere_is_refused(origin):
    passed, sent = call({"host": "127.0.0.1:8300", "origin": origin})
    assert not passed and refused(sent)


def test_a_cross_site_request_without_origin_is_refused():
    passed, sent = call({"host": "127.0.0.1:8300", "sec-fetch-site": "cross-site"})
    assert not passed and refused(sent)


def test_a_foreign_websocket_is_closed_not_answered():
    passed, sent = call({"host": "127.0.0.1:8300", "origin": "http://evil.example"}, kind="websocket")
    assert not passed and sent == [{"type": "websocket.close", "code": 4403}]


@pytest.mark.parametrize("origin, allowed", [
    (None, True),
    ("", True),
    ("http://127.0.0.1:5300", True),
    ("http://localhost:5301", True),
    ("http://[::1]:8300", True),
    ("tauri://localhost", True),
    ("http://tauri.localhost", True),
    ("http://evil.example", False),
    ("http://127.0.0.1.evil.example", False),
    ("null", False),
])
def test_the_mcp_endpoint_takes_only_local_origins(origin, allowed):
    assert _local_origin(origin) is allowed
