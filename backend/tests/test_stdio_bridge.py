import json
import os
import socket
import subprocess
import sys
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import pytest

from conftest import REPO

BRIDGE = REPO / "mcp" / "server.py"


class Fake(BaseHTTPRequestHandler):
    seen: list = []
    status = 200

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("content-length") or 0)).decode()
        Fake.seen.append({"path": self.path, "body": body, "headers": {k.lower(): v for k, v in self.headers.items()}})
        msg = json.loads(body)
        if Fake.status != 200:
            self.send_response(Fake.status)
            self.end_headers()
            return
        if msg.get("id") is None:
            self.send_response(202)
            self.end_headers()
            return
        reply = json.dumps({"jsonrpc": "2.0", "id": msg["id"], "result": {"echo": msg.get("method")}}).encode()
        self.send_response(200)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(reply)))
        self.end_headers()
        self.wfile.write(reply)

    def log_message(self, *args):
        pass


@pytest.fixture
def service():
    Fake.seen, Fake.status = [], 200
    server = ThreadingHTTPServer(("127.0.0.1", 0), Fake)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    yield f"http://127.0.0.1:{server.server_address[1]}"
    server.shutdown()


def bridge(lines: list[str], url: str, **extra) -> tuple[list[dict], str, int]:
    env = {k: v for k, v in os.environ.items() if not k.startswith(("FORMSHOT_", "FSH_"))}
    env.update({"FORMSHOT_SERVICE": url, "FORMSHOT_MCP_AUTOSTART": "0", **extra})
    done = subprocess.run([sys.executable, "-I", str(BRIDGE)], input="\n".join(lines) + "\n", capture_output=True, text=True, env=env, timeout=60)
    return [json.loads(line) for line in done.stdout.splitlines() if line.strip()], done.stderr, done.returncode


def free_port() -> int:
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


def test_requests_reach_the_service_unchanged_with_the_callers_headers(service):
    line = json.dumps({"jsonrpc": "2.0", "id": 1, "method": "tools/list", "params": {"_meta": {"io.modelcontextprotocol/protocolVersion": "2026-07-28"}}})
    out, _, code = bridge([line], service, FORMSHOT_AGENT="claude-code", FORMSHOT_MCP_PROFILE="restricted", FORMSHOT_TAB_TOKEN="t0k")
    assert code == 0
    assert out == [{"jsonrpc": "2.0", "id": 1, "result": {"echo": "tools/list"}}]
    sent = Fake.seen[0]
    assert sent["path"] == "/mcp" and sent["body"].strip() == line
    assert sent["headers"]["mcp-protocol-version"] == "2026-07-28"
    assert sent["headers"]["x-formshot-agent"] == "claude-code"
    assert sent["headers"]["x-formshot-mcp-profile"] == "restricted"
    assert sent["headers"]["x-formshot-tab"] == "t0k"


def test_answers_keep_the_order_and_ids_of_requests(service):
    lines = [json.dumps({"jsonrpc": "2.0", "id": i, "method": f"m{i}"}) for i in range(1, 6)]
    out, _, _ = bridge(lines, service)
    assert [m["id"] for m in out] == [1, 2, 3, 4, 5]
    assert [m["result"]["echo"] for m in out] == ["m1", "m2", "m3", "m4", "m5"]


def test_a_notification_is_forwarded_and_gets_no_answer(service):
    out, _, _ = bridge([json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"}), "", "   "], service)
    assert out == []
    assert len(Fake.seen) == 1


def test_a_line_that_is_not_json_gets_a_parse_error(service):
    out, _, _ = bridge(["{not json", json.dumps({"jsonrpc": "2.0", "id": 9, "method": "ping"})], service)
    assert out[0] == {"jsonrpc": "2.0", "id": None, "error": {"code": -32700, "message": "Parse error"}}
    assert out[1]["id"] == 9
    assert len(Fake.seen) == 1


def test_a_service_without_mcp_answers_method_not_found(service):
    Fake.status = 404
    out, err, _ = bridge([json.dumps({"jsonrpc": "2.0", "id": "a", "method": "tools/list"})], service)
    assert out == [{"jsonrpc": "2.0", "id": "a", "error": {"code": -32601, "message": out[0]["error"]["message"]}}]
    assert "no MCP endpoint" in out[0]["error"]["message"]


def test_no_service_is_an_error_with_the_same_id_not_a_crash():
    url = f"http://127.0.0.1:{free_port()}"
    out, err, code = bridge([json.dumps({"jsonrpc": "2.0", "id": 4, "method": "tools/list"}),
                             json.dumps({"jsonrpc": "2.0", "method": "notifications/initialized"})], url)
    assert code == 0
    assert len(out) == 1 and out[0]["id"] == 4 and out[0]["error"]["code"] == -32000
    assert "not running" in out[0]["error"]["message"]
    assert "not answering" in err


@pytest.mark.parametrize("url", ["http://192.168.1.10:8300", "http://evil.example:8300", "http://127.0.0.1.evil.example"])
def test_the_bridge_refuses_to_talk_to_anything_but_this_computer(url):
    out, err, code = bridge([json.dumps({"jsonrpc": "2.0", "id": 1, "method": "ping"})], url)
    assert code != 0 and out == []
    assert "only talks to the local FormShot service" in err


def test_the_bridge_ignores_proxy_settings(service):
    out, _, _ = bridge([json.dumps({"jsonrpc": "2.0", "id": 1, "method": "ping"})], service,
                       HTTP_PROXY="http://127.0.0.1:9", http_proxy="http://127.0.0.1:9", NO_PROXY="")
    assert out and out[0]["result"]["echo"] == "ping"
