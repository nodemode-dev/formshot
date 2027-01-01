"""FormCAD's kernel worker: whether it is here, and fetching it from formai-binaries (0.5.0)."""

import hashlib
import json
import os
import platform
import shutil
import sys
import tarfile
import tempfile
import threading
import time
import urllib.error
import urllib.request
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from starlette.concurrency import run_in_threadpool

from app import android, window_key

PROGRAM = "formcad-kernel"
RELEASE = "8.0.1"
TAG = f"occt-{RELEASE}"
RECORD_NAME = "occt-licence.json"
RECORD_SHA256 = "78817041308252ee544019c8f73e9663db8249975e08a1a5dacb4a85eaa0b621"
SUMS_NAME = "SHA256SUMS"
PROTOCOL = 2
BASE = "https://github.com/nodemode-dev/formai-binaries/releases/download"
AGENT = "formshot-cad-fetch"
CHUNK = 1 << 20

router = APIRouter(prefix="/api/cad", tags=["cad"])

_lock = threading.Lock()
_job = {"state": "idle", "stage": "", "fraction": 0.0, "message": "", "tag": TAG}


class FetchError(RuntimeError):
    pass


def host_triple() -> str:
    machine = platform.machine().lower()
    arch = "aarch64" if machine in ("arm64", "aarch64") else "x86_64" if machine in ("x86_64", "amd64") else machine
    if sys.platform == "darwin":
        return f"{arch}-apple-darwin"
    if sys.platform.startswith("win"):
        return f"{arch}-pc-windows-msvc"
    return f"{arch}-unknown-linux-gnu"


def exe_name() -> str:
    return PROGRAM + (".exe" if sys.platform.startswith("win") else "")


def cache_dir() -> Path:
    override = os.environ.get("FORMSHOT_CACHE", "").strip()
    if override:
        return Path(override).expanduser()
    if sys.platform == "darwin":
        return Path.home() / "Library" / "Caches"
    if sys.platform.startswith("win"):
        return Path(os.environ.get("LOCALAPPDATA") or Path.home() / "AppData" / "Local")
    xdg = os.environ.get("XDG_CACHE_HOME", "").strip()
    return Path(xdg) if xdg and Path(xdg).is_absolute() else Path.home() / ".cache"


def workers_dir() -> Path:
    return cache_dir() / "formshot" / "workers"


def release_base() -> str:
    return (os.environ.get("FORMSHOT_CAD_RELEASE_URL", "").strip() or f"{BASE}/{TAG}").rstrip("/")


def sha256_file(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(CHUNK), b""):
            digest.update(block)
    return digest.hexdigest()


def download(url: str, target: Path | None, progress=None, timeout: float = 60.0) -> tuple[bytes | None, str]:
    request = urllib.request.Request(url, headers={"User-Agent": AGENT})
    digest = hashlib.sha256()
    held = bytearray()
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:
            total = int(response.headers.get("content-length") or 0)
            done = 0
            handle = target.open("wb") if target is not None else None
            try:
                while True:
                    block = response.read(CHUNK)
                    if not block:
                        break
                    digest.update(block)
                    done += len(block)
                    if handle is not None:
                        handle.write(block)
                    else:
                        held.extend(block)
                    if progress is not None:
                        progress(done, total)
            finally:
                if handle is not None:
                    handle.close()
    except urllib.error.HTTPError as error:
        raise FetchError(f"{url} answered {error.code}.") from None
    except (urllib.error.URLError, OSError, ValueError) as error:
        raise FetchError(f"{url} could not be downloaded ({getattr(error, 'reason', error)}).") from None
    return (None if target is not None else bytes(held)), digest.hexdigest()


def record_cache() -> Path:
    return workers_dir() / ".records" / f"{TAG}.json"


def parse_record(raw: bytes, where: str) -> dict:
    found = hashlib.sha256(raw).hexdigest()
    if found != RECORD_SHA256:
        raise FetchError(f"The record from {where} does not match the SHA-256 this FormShot pins for {TAG}. Nothing was installed.")
    try:
        record = json.loads(raw.decode("utf-8"))
    except (UnicodeDecodeError, ValueError):
        raise FetchError(f"The record from {where} is not JSON.") from None
    if not isinstance(record, dict) or record.get("program") != PROGRAM or str(record.get("release")) != RELEASE:
        raise FetchError(f"The record from {where} is not the {PROGRAM} {RELEASE} record.")
    return record


def load_record(allow_network: bool = True, timeout: float = 60.0) -> dict:
    local = os.environ.get("FORMSHOT_CAD_RECORD", "").strip()
    if local:
        try:
            return parse_record(Path(local).read_bytes(), local)
        except OSError as error:
            raise FetchError(f"The record {local} could not be read ({error}).") from None
    cached = record_cache()
    if cached.is_file():
        try:
            return parse_record(cached.read_bytes(), str(cached))
        except (OSError, FetchError):
            pass
    if not allow_network:
        raise FetchError("The published record has not been downloaded yet.")
    url = f"{release_base()}/{RECORD_NAME}"
    raw, _ = download(url, None, timeout=timeout)
    record = parse_record(raw or b"", url)
    try:
        cached.parent.mkdir(parents=True, exist_ok=True)
        tmp = cached.with_suffix(".tmp")
        tmp.write_bytes(raw or b"")
        os.replace(tmp, cached)
    except OSError:
        pass
    return record


def target_of(record: dict, triple: str) -> dict:
    target = (record.get("targets") or {}).get(triple)
    if not isinstance(target, dict) or not target.get("files") or not target.get("archive") or not target.get("folder"):
        have = ", ".join(sorted((record.get("targets") or {}).keys())) or "none"
        raise FetchError(f"The published record for {TAG} has no worker for this computer ({triple}); it has {have}. Nothing was downloaded.")
    return target


def published(allow_network: bool = True) -> dict:
    triple = host_triple()
    out = {"tag": TAG, "release": RELEASE, "triple": triple, "source": release_base()}
    try:
        target = target_of(load_record(allow_network, timeout=15.0), triple)
    except FetchError as error:
        out.update(available=False, reason=str(error))
        return out
    files = target.get("files") or []
    out.update(
        available=True,
        archive=target.get("archive"),
        folder=target.get("folder"),
        program=(target.get("programs") or [exe_name()])[0],
        protocol=target.get("protocol"),
        files=len(files),
        bytes=sum(int(f.get("bytes") or 0) for f in files),
        minimum_os=target.get("minimum_os"),
    )
    return out


def archive_sha256(sums: bytes, archive: str) -> str:
    want = None
    record_line = None
    for line in sums.decode("utf-8", "replace").splitlines():
        parts = line.strip().split()
        if len(parts) != 2:
            continue
        digest, name = parts[0].lower(), parts[1].lstrip("*")
        if name == archive:
            want = digest
        elif name == RECORD_NAME:
            record_line = digest
    if record_line != RECORD_SHA256:
        raise FetchError(f"{SUMS_NAME} of {TAG} does not list the pinned record. Nothing was installed.")
    if not want:
        raise FetchError(f"{SUMS_NAME} of {TAG} does not list {archive}. Nothing was installed.")
    return want


def inside(root: Path, path: Path) -> bool:
    try:
        path.resolve().relative_to(root.resolve())
        return True
    except (OSError, ValueError):
        return False


def verify_tree(root: Path, target: dict, progress=None) -> None:
    files = target.get("files") or []
    expected = {}
    for entry in files:
        rel = str(entry.get("path") or "")
        if not rel or rel.startswith("/") or ".." in Path(rel).parts:
            raise FetchError(f"The record names an unsafe path {rel!r}. Nothing was installed.")
        expected[rel] = entry
    present = {p.relative_to(root).as_posix() for p in root.rglob("*") if p.is_file() or p.is_symlink()}
    for rel in present:
        if rel not in expected:
            raise FetchError(f"{rel} is in the download but not in the record. Nothing was installed.")
    for i, (rel, entry) in enumerate(expected.items()):
        path = root / rel
        if rel not in present or not path.is_file():
            raise FetchError(f"{rel} is missing from the download. Nothing was installed.")
        link = entry.get("link")
        if link:
            if not path.is_symlink() or os.readlink(path) != link or not inside(root, path):
                raise FetchError(f"{rel} is not the link the record describes. Nothing was installed.")
        elif path.is_symlink():
            raise FetchError(f"{rel} is a link the record does not describe. Nothing was installed.")
        if sha256_file(path) != str(entry.get("sha256") or "").lower():
            raise FetchError(f"{rel} does not match the SHA-256 in the record. Nothing was installed.")
        if progress is not None and i % 50 == 0:
            progress(i, len(expected))


def install(report=print) -> Path:
    triple = host_triple()
    report("record", 0.0, f"Reading the published record for {TAG}.")
    record = load_record()
    target = target_of(record, triple)
    if int(target.get("protocol") or 0) != PROTOCOL:
        raise FetchError(f"The published worker speaks protocol {target.get('protocol')}; this FormShot speaks {PROTOCOL}. Nothing was installed.")
    archive = str(target["archive"])
    folder = str(target["folder"])
    if "/" in archive or "/" in folder or folder in ("", ".", ".."):
        raise FetchError("The record names an unsafe archive or folder. Nothing was installed.")
    sums, _ = download(f"{release_base()}/{SUMS_NAME}", None)
    want = archive_sha256(sums or b"", archive)
    root = workers_dir()
    root.mkdir(parents=True, exist_ok=True)
    for stale in root.glob(".fetch-*"):
        if stale.is_dir() and time.time() - stale.stat().st_mtime > 3600:
            shutil.rmtree(stale, ignore_errors=True)
    work = Path(tempfile.mkdtemp(prefix=".fetch-", dir=root))
    try:
        bundle = work / archive
        report("download", 0.0, f"Downloading {archive}.")
        _, got = download(f"{release_base()}/{archive}", bundle, lambda done, total: report("download", done / total if total else 0.0, f"Downloading {archive}."), timeout=120.0)
        if got != want:
            raise FetchError(f"{archive} does not match its SHA-256 in {SUMS_NAME}. Nothing was installed.")
        report("unpack", 0.0, "Unpacking.")
        unpacked = work / "u"
        unpacked.mkdir()
        try:
            with tarfile.open(bundle) as tar:
                tar.extractall(unpacked, filter="data")
        except (tarfile.TarError, OSError) as error:
            raise FetchError(f"{archive} could not be unpacked ({error}). Nothing was installed.") from None
        bundle.unlink()
        tree = unpacked / folder
        if not tree.is_dir():
            raise FetchError(f"{archive} does not hold the folder {folder}. Nothing was installed.")
        report("verify", 0.0, "Checking every file against the record.")
        verify_tree(tree, target, lambda i, n: report("verify", i / n if n else 1.0, "Checking every file against the record."))
        program = tree / str((target.get("programs") or [exe_name()])[0])
        if not program.is_file():
            raise FetchError(f"{program.name} is not in the download. Nothing was installed.")
        if not sys.platform.startswith("win"):
            program.chmod(0o755)
        destination = root / TAG
        if destination.exists():
            os.replace(destination, work / "old")
        os.replace(tree, destination)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    report("done", 1.0, f"{TAG} is installed in {destination}.")
    return destination


def installed() -> list[dict]:
    root = workers_dir()
    out = []
    if root.is_dir():
        for folder in sorted(p for p in root.iterdir() if p.is_dir() and not p.name.startswith(".")):
            program = folder / exe_name()
            if program.is_file():
                out.append({"tag": folder.name, "path": str(program)})
    return out


def _set(state: str, stage: str, fraction: float, message: str) -> None:
    with _lock:
        _job.update(state=state, stage=stage, fraction=round(max(0.0, min(1.0, fraction)), 4), message=message, at=time.time())
        snapshot = dict(_job)
    try:
        from app.agent import events

        events.publish("cad.worker", **snapshot)
    except Exception:
        pass


def _run() -> None:
    last = {"at": 0.0, "stage": ""}

    def report(stage: str, fraction: float, message: str) -> None:
        now = time.monotonic()
        if stage != last["stage"] or now - last["at"] > 0.25 or fraction >= 1.0:
            last.update(at=now, stage=stage)
            _set("running" if stage != "done" else "done", stage, fraction, message)

    try:
        install(report)
    except FetchError as error:
        _set("failed", "", 0.0, str(error))
    except Exception as error:
        _set("failed", "", 0.0, f"The worker could not be installed ({error}). Nothing was installed.")


def engine_status(probe: bool = False) -> dict:
    try:
        from app.engine import EngineError, EngineUnavailable, engine

        try:
            return engine.dispatch("cad.status", {"probe": True} if probe else {})
        except (EngineError, EngineUnavailable) as error:
            return {"available": False, "reason": f"The engine could not be asked ({error})."}
    except Exception as error:
        return {"available": False, "reason": f"The engine could not be asked ({error})."}


def status(allow_network: bool = True, probe: bool = False) -> dict:
    with _lock:
        job = dict(_job)
    return {
        "worker": engine_status(probe),
        "published": published(allow_network),
        "installed": installed(),
        "cache": str(workers_dir()),
        "fetch": job,
    }


@router.get("/worker")
async def worker_status(probe: bool = False) -> dict:
    return await run_in_threadpool(status, True, probe)


@router.post("/worker/fetch")
async def worker_fetch(request: Request) -> dict:
    window_key.require(request)
    android.refuse_http(android.DOWNLOADS.format(what="Reading STEP and IGES files"))
    with _lock:
        if _job["state"] == "running":
            return {"started": False, "fetch": dict(_job)}

    def check() -> dict:
        try:
            return target_of(load_record(), host_triple())
        except FetchError as error:
            raise HTTPException(409, str(error)) from None

    await run_in_threadpool(check)
    with _lock:
        if _job["state"] == "running":
            return {"started": False, "fetch": dict(_job)}
        _job.update(state="running", stage="record", fraction=0.0, message="Starting.")
    threading.Thread(target=_run, name="cad-worker-fetch", daemon=True).start()
    with _lock:
        return {"started": True, "fetch": dict(_job)}


def main(argv: list[str]) -> int:
    command = argv[0] if argv else "fetch"
    if command == "status":
        print(json.dumps({"published": published(), "installed": installed(), "cache": str(workers_dir())}, indent=2))
        return 0
    if command != "fetch":
        print("usage: cad_worker [fetch|status]", file=sys.stderr)
        return 2
    shown = {"stage": None, "tenth": -1}

    def report(stage: str, fraction: float, message: str) -> None:
        tenth = int(fraction * 10)
        if stage != shown["stage"] or tenth != shown["tenth"]:
            shown.update(stage=stage, tenth=tenth)
            print(f"[formshot] {stage:8} {fraction * 100:5.1f}%  {message}", flush=True)

    try:
        where = install(report)
    except FetchError as error:
        print(f"[formshot] error: {error}", file=sys.stderr)
        return 1
    print(f"[formshot] worker ready: {where / exe_name()}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
