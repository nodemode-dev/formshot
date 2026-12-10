import asyncio
import json

import pytest
from fastapi import HTTPException
from starlette.requests import Request

from app import window_key


class Reply:
    def __init__(self, status_code: int, body: dict):
        self.status_code = status_code
        self.text = json.dumps(body)
        self._body = body

    def json(self) -> dict:
        return self._body


class Claims:
    def post(self, path: str, json=None) -> Reply:
        raw = b"" if json is None else __import__("json").dumps(json).encode()

        async def receive():
            return {"type": "http.request", "body": raw, "more_body": False}

        request = Request({"type": "http", "method": "POST", "path": path, "headers": [], "query_string": b""}, receive)
        try:
            return Reply(200, asyncio.run(window_key.claim_key(request)))
        except HTTPException as error:
            return Reply(error.status_code, {"detail": error.detail})


@pytest.fixture
def claims(monkeypatch):
    monkeypatch.delenv(window_key.STDOUT_ENV, raising=False)
    monkeypatch.delenv("FORMSHOT_HEADLESS", raising=False)
    monkeypatch.delenv("FSH_HEADLESS", raising=False)
    monkeypatch.setitem(window_key.STATE, "claimed", False)
    monkeypatch.setitem(window_key.STATE, "secondClaim", False)
    return Claims()


def printed(monkeypatch, on: bool):
    if on:
        monkeypatch.setenv(window_key.CLAIM_PRINT_ENV, "1")
    else:
        monkeypatch.delenv(window_key.CLAIM_PRINT_ENV, raising=False)
        monkeypatch.delenv(window_key.CLAIM_ENV, raising=False)
        monkeypatch.setattr(window_key.sys.stderr, "isatty", lambda: False, raising=False)


@pytest.mark.parametrize("body", [None, {}, {"code": ""}, {"code": "x" * 24}])
def test_the_first_caller_without_the_claim_code_gets_no_key(claims, monkeypatch, body):
    printed(monkeypatch, True)
    r = claims.post("/api/window/key", json=body) if body is not None else claims.post("/api/window/key")
    assert r.status_code in (403, 404)
    assert window_key.KEY not in r.text
    assert window_key.STATE["claimed"] is False


def test_the_window_opened_at_the_printed_address_gets_the_key_once(claims, monkeypatch):
    printed(monkeypatch, True)
    first = claims.post("/api/window/key", json={"code": window_key.CLAIM_CODE})
    assert first.status_code == 200 and first.json()["key"] == window_key.KEY
    again = claims.post("/api/window/key", json={"code": window_key.CLAIM_CODE})
    assert again.status_code == 409
    assert window_key.STATE["secondClaim"] is True


def test_a_service_with_no_terminal_hands_out_no_key(claims, monkeypatch):
    printed(monkeypatch, False)
    r = claims.post("/api/window/key", json={"code": window_key.CLAIM_CODE})
    assert r.status_code == 404
    assert window_key.STATE["claimed"] is False


def test_the_claim_address_is_printed_only_where_a_person_reads_it(monkeypatch, capsys):
    printed(monkeypatch, False)
    monkeypatch.delenv(window_key.STDOUT_ENV, raising=False)
    assert window_key.announce("http://127.0.0.1:1") is False
    assert window_key.CLAIM_CODE not in capsys.readouterr().err
    printed(monkeypatch, True)
    assert window_key.announce("http://127.0.0.1:1") is True
    assert f"#claim={window_key.CLAIM_CODE}" in capsys.readouterr().err
    monkeypatch.setenv(window_key.STDOUT_ENV, "1")
    assert window_key.announce("http://127.0.0.1:1") is False


def test_a_reload_keeps_the_window_and_the_claim_closed(tmp_path, monkeypatch):
    import os
    import stat

    code = "reload-claim-code-0123456789"
    monkeypatch.delenv(window_key.STDOUT_ENV, raising=False)
    monkeypatch.setattr(window_key, "_CLAIM_GIVEN", code)
    monkeypatch.setattr(window_key, "CLAIM_CODE", code)
    monkeypatch.setattr(window_key, "STATE", {"claimed": False, "secondClaim": False})
    monkeypatch.setattr(window_key, "_DIGESTS", {"key": window_key._digest(window_key.KEY)})
    monkeypatch.setattr(window_key, "_SESSION", {"path": None})
    assert window_key.restore(tmp_path) is False
    key = window_key.claim(code)
    assert key and window_key.valid(key)
    saved = tmp_path / window_key.SESSION_FILE
    assert key not in saved.read_text()
    if os.name != "nt":
        assert stat.S_IMODE(os.stat(saved).st_mode) == 0o600
    monkeypatch.setattr(window_key, "STATE", {"claimed": False, "secondClaim": False})
    monkeypatch.setattr(window_key, "_DIGESTS", {"key": window_key._digest("a-new-process-key")})
    assert window_key.restore(tmp_path) is True
    assert window_key.valid(key)
    assert window_key.claim(code) is None


def test_a_claim_code_from_the_environment_alone_does_not_print(monkeypatch):
    monkeypatch.delenv(window_key.STDOUT_ENV, raising=False)
    monkeypatch.delenv(window_key.CLAIM_PRINT_ENV, raising=False)
    monkeypatch.setattr(window_key, "_CLAIM_GIVEN", "given-by-a-launcher-0123")
    monkeypatch.setattr(window_key.sys.stderr, "isatty", lambda: False, raising=False)
    assert window_key.claim_printable() is False


@pytest.mark.parametrize("name", ["FormShot window‮", "x" * 200, "Ｃlaude second line"])
def test_the_question_labels_every_outside_agent_and_escapes_its_name(name):
    from app.agent import consent

    shown = consent.asker(name)
    assert shown.startswith("Outside agent: ")
    assert len(shown) <= len("Outside agent: ") + consent.NAME_MAX
    assert not any(ch in shown for ch in "‮ ")
    assert "Ｃ" not in shown


def _fresh_engine(monkeypatch, code: str) -> None:
    monkeypatch.delenv(window_key.STDOUT_ENV, raising=False)
    monkeypatch.setattr(window_key, "_CLAIM_GIVEN", code)
    monkeypatch.setattr(window_key, "CLAIM_CODE", code)
    monkeypatch.setattr(window_key, "STATE", {"claimed": False, "secondClaim": False})
    monkeypatch.setattr(window_key, "_DIGESTS", {"key": window_key._digest("this-process-key")})
    monkeypatch.setattr(window_key, "_SESSION", {"path": None})


def _plant(path, record: dict) -> None:
    import os

    fd = os.open(path, os.O_WRONLY | os.O_CREAT | os.O_TRUNC, 0o600)
    with os.fdopen(fd, "w") as handle:
        json.dump(record, handle)


def test_a_planted_session_record_does_not_make_a_window(tmp_path, monkeypatch):
    code = "planted-claim-code-0123456789"
    _fresh_engine(monkeypatch, code)
    _plant(tmp_path / window_key.SESSION_FILE, {"code": window_key._digest(code).hex(), "key": window_key._digest("attacker-key").hex()})
    assert window_key.restore(tmp_path) is False
    assert not window_key.valid("attacker-key")
    assert window_key.claim(code)


def test_the_session_record_holds_no_digest_of_the_claim_code(tmp_path, monkeypatch):
    code = "record-claim-code-0123456789"
    _fresh_engine(monkeypatch, code)
    window_key.restore(tmp_path)
    assert window_key.claim(code)
    assert window_key._digest(code).hex() not in (tmp_path / window_key.SESSION_FILE).read_text()


def test_a_session_record_others_can_read_is_not_restored(tmp_path, monkeypatch):
    import os

    if os.name == "nt":
        pytest.skip("file modes")
    code = "mode-claim-code-0123456789"
    _fresh_engine(monkeypatch, code)
    window_key.restore(tmp_path)
    key = window_key.claim(code)
    os.chmod(tmp_path / window_key.SESSION_FILE, 0o644)
    _fresh_engine(monkeypatch, code)
    assert window_key.restore(tmp_path) is False
    assert not window_key.valid(key)


def test_a_session_record_that_is_a_link_is_not_restored(tmp_path, monkeypatch):
    import os

    code = "link-claim-code-0123456789"
    _fresh_engine(monkeypatch, code)
    window_key.restore(tmp_path)
    key = window_key.claim(code)
    saved = tmp_path / window_key.SESSION_FILE
    os.rename(saved, tmp_path / "elsewhere.json")
    try:
        saved.symlink_to(tmp_path / "elsewhere.json")
    except OSError:
        pytest.skip("symlinks are not available")
    _fresh_engine(monkeypatch, code)
    assert window_key.restore(tmp_path) is False
    assert not window_key.valid(key)


def test_no_claim_code_means_no_restore(tmp_path, monkeypatch):
    code = "nocode-claim-code-0123456789"
    _fresh_engine(monkeypatch, code)
    window_key.restore(tmp_path)
    key = window_key.claim(code)
    _fresh_engine(monkeypatch, "")
    assert window_key.restore(tmp_path) is False
    assert not window_key.valid(key)
