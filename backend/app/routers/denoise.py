"""Open Image Denoise: whether it is here, and fetching it from formai-binaries (0.8.0)."""

import hashlib
import json
import os
import shutil
import sys
import tarfile
import tempfile
import threading
import time
import zipfile
from pathlib import Path

from fastapi import APIRouter, HTTPException, Request
from starlette.concurrency import run_in_threadpool

from app import android, window_key
from app.routers.cad import FetchError, cache_dir, download, host_triple, sha256_file

RELEASE = "2.5.1"
TAG = f"oidn-{RELEASE}"
BASE = "https://github.com/nodemode-dev/formai-binaries/releases/download"
UPSTREAM = f"https://github.com/RenderKit/oidn/releases/download/v{RELEASE}"
CHUNK = 1 << 20
LIBRARIES = ("libOpenImageDenoise.so.2", "libOpenImageDenoise.2.dylib", "OpenImageDenoise.dll")

RECORD = {
    "schema": 2,
    "program": "openimagedenoise",
    "release": RELEASE,
    "licence": "Apache-2.0",
    "documents": {
        "LICENSE.txt": "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30",
        "third-party-programs.txt": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f",
        "third-party-programs-oneTBB.txt": "1634857eb058dce5278c57a832b8974190785145f4be9acdbdb511f3a0c4091c",
    },
    "source": {
        "upstream": [
            {
                "name": "Intel Open Image Denoise",
                "version": RELEASE,
                "licence": "Apache-2.0",
                "url": f"{UPSTREAM}/oidn-{RELEASE}.src.tar.gz",
                "sha256": "e71fd043a70f1cc80e301d1b90df6c1f536098c4dd94baa612742f6db3369c36",
            }
        ],
        "asset": f"oidn-{RELEASE}.src.tar.gz",
    },
    "upstream_release": UPSTREAM,
    "targets": {
        "x86_64-unknown-linux-gnu": {
            "archive": "oidn-2.5.1.x86_64.linux.tar.gz",
            "archive_sha256": "743c3e2aff8c220d5d70fe6cb970fb3d36f2702d2693c61d1d148e404cf37cd6",
            "archive_bytes": 66613458,
            "folder": "oidn-2.5.1.x86_64.linux",
            "library_dir": "lib",
            "library": "lib/libOpenImageDenoise.so.2",
            "libraries_found_by": "RPATH $ORIGIN/../lib in every library; the core loads the device modules from its own folder",
            "minimum_os": "Linux x86_64 with glibc 2.27 and libstdc++ from GCC 7 (GLIBCXX_3.4.22)",
            "system_libraries_needed": ["libc.so.6", "libm.so.6", "libdl.so.2", "libpthread.so.0", "librt.so.1", "libstdc++.so.6", "libgcc_s.so.1", "libcuda.so.1 (CUDA device only, from the NVIDIA driver)", "libamdhip64.so.7 (HIP device only, from ROCm)"],
            "files": [
                {"path": "lib/libOpenImageDenoise.so.2.5.1", "sha256": "8f8b88740eb4bec96c0d0aa84ad54758b3732ed4529ee77af7892e7df618ef79", "bytes": 124496},
                {"path": "lib/libOpenImageDenoise.so.2", "sha256": "8f8b88740eb4bec96c0d0aa84ad54758b3732ed4529ee77af7892e7df618ef79", "bytes": 124496, "link": "libOpenImageDenoise.so.2.5.1"},
                {"path": "lib/libOpenImageDenoise_core.so.2.5.1", "sha256": "34282521f0456c67e1005a1b2c29b65845223af354f173c0e7993c545cab033e", "bytes": 50659544},
                {"path": "lib/libOpenImageDenoise_device_cpu.so.2.5.1", "sha256": "9d43cabeaba31afe9d571c449625d76cf35b72398b7138204c41a688fbb50d11", "bytes": 694744},
                {"path": "lib/libOpenImageDenoise_device_cuda.so.2.5.1", "sha256": "c66a2a012c66ca014af87bccbcba24784879396b5c9f2b8cff0506e3b5965109", "bytes": 3424344},
                {"path": "lib/libOpenImageDenoise_device_hip.so.2.5.1", "sha256": "4a27a257d2351594b106c68638ee67e4961d8294ed4a5d2a4b59180b8e55fa58", "bytes": 12831328},
                {"path": "lib/libtbb.so.12.19", "sha256": "2c1fcbc65a33771a5e02a201734774252528e10f57cef9e2f902fe209c0319e1", "bytes": 4462408},
                {"path": "lib/libtbb.so.12", "sha256": "2c1fcbc65a33771a5e02a201734774252528e10f57cef9e2f902fe209c0319e1", "bytes": 4462408, "link": "libtbb.so.12.19"},
                {"path": "doc/LICENSE.txt", "sha256": "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30", "bytes": 11358},
                {"path": "doc/third-party-programs.txt", "sha256": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f", "bytes": 34574},
                {"path": "doc/third-party-programs-oneTBB.txt", "sha256": "1634857eb058dce5278c57a832b8974190785145f4be9acdbdb511f3a0c4091c", "bytes": 11631},
            ],
        },
        "aarch64-apple-darwin": {
            "archive": "oidn-2.5.1.arm64.macos.tar.gz",
            "archive_sha256": "98e0aca8e7ab69e9f4f0191582a500fd8b0d9085d68662f18ab6469e934a6efd",
            "archive_bytes": 51382095,
            "folder": "oidn-2.5.1.arm64.macos",
            "library_dir": "lib",
            "library": "lib/libOpenImageDenoise.2.dylib",
            "libraries_found_by": "install names @rpath/... with LC_RPATH @loader_path/../lib",
            "minimum_os": "macOS 11",
            "system_libraries_needed": ["/usr/lib/libc++.1.dylib", "/usr/lib/libSystem.B.dylib", "/usr/lib/libobjc.A.dylib", "Accelerate, Foundation, CoreFoundation, Metal, MetalPerformanceShaders, MetalPerformanceShadersGraph frameworks"],
            "files": [
                {"path": "lib/libOpenImageDenoise.2.5.1.dylib", "sha256": "c735579f570f32659f2626cb7165bb0d81a3d1284f93e1eb6d4037971d05789e", "bytes": 173712},
                {"path": "lib/libOpenImageDenoise.2.dylib", "sha256": "c735579f570f32659f2626cb7165bb0d81a3d1284f93e1eb6d4037971d05789e", "bytes": 173712, "link": "libOpenImageDenoise.2.5.1.dylib"},
                {"path": "lib/libOpenImageDenoise_core.2.5.1.dylib", "sha256": "9089529de33c3d5e0fd070e5aa0659e5b672b2d510e2944943f83c7bb9343537", "bytes": 51017392},
                {"path": "lib/libOpenImageDenoise_device_cpu.2.5.1.dylib", "sha256": "68b9900563aa68d89e55a16d2a1dc22e41a8f6efa20c9aae7ac21008650db23b", "bytes": 336752},
                {"path": "lib/libOpenImageDenoise_device_metal.2.5.1.dylib", "sha256": "d99601ff78c96a7eb6ca93bb2dc7ecf1aa1599a645fcbb4376ac2380069eb811", "bytes": 254816},
                {"path": "lib/libtbb.12.19.dylib", "sha256": "1fbe446c604e4b390d1dcdee0ba8b6b78358bf3cad9357a86dc3ffa01c923e3c", "bytes": 370032},
                {"path": "lib/libtbb.12.dylib", "sha256": "1fbe446c604e4b390d1dcdee0ba8b6b78358bf3cad9357a86dc3ffa01c923e3c", "bytes": 370032, "link": "libtbb.12.19.dylib"},
                {"path": "doc/LICENSE.txt", "sha256": "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30", "bytes": 11358},
                {"path": "doc/third-party-programs.txt", "sha256": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f", "bytes": 34574},
                {"path": "doc/third-party-programs-oneTBB.txt", "sha256": "1634857eb058dce5278c57a832b8974190785145f4be9acdbdb511f3a0c4091c", "bytes": 11631},
            ],
        },
        "x86_64-apple-darwin": {
            "archive": "oidn-2.5.1.x86_64.macos.tar.gz",
            "archive_sha256": "a4341639005a33ce0d944bd7c771ce34de1465be7eb3189b7c3b5b0064429832",
            "archive_bytes": 51748390,
            "folder": "oidn-2.5.1.x86_64.macos",
            "library_dir": "lib",
            "library": "lib/libOpenImageDenoise.2.dylib",
            "libraries_found_by": "install names @rpath/... with LC_RPATH @loader_path/../lib",
            "minimum_os": "macOS 10.11",
            "system_libraries_needed": ["/usr/lib/libc++.1.dylib", "/usr/lib/libSystem.B.dylib"],
            "files": [
                {"path": "lib/libOpenImageDenoise.2.5.1.dylib", "sha256": "4e3072b0a75bfb20a12848bedc058f0fa9ba3c086cf1988ab0fdf964ae18254f", "bytes": 141504},
                {"path": "lib/libOpenImageDenoise.2.dylib", "sha256": "4e3072b0a75bfb20a12848bedc058f0fa9ba3c086cf1988ab0fdf964ae18254f", "bytes": 141504, "link": "libOpenImageDenoise.2.5.1.dylib"},
                {"path": "lib/libOpenImageDenoise_core.2.5.1.dylib", "sha256": "428d0e01331c52e8c38f28fa5a97367b37b96febdc8b0bf5ecb87adf680ba233", "bytes": 51253936},
                {"path": "lib/libOpenImageDenoise_device_cpu.2.5.1.dylib", "sha256": "32e8a0aa264a87c4b930a23fe55004957392fea70126fd66e16512882306c7fd", "bytes": 612208},
                {"path": "lib/libtbb.12.19.dylib", "sha256": "1b0bcc0747dc23a809d1db03f35ac8423c55f6f1fd89b164da348a3c2c0a1e63", "bytes": 483856},
                {"path": "lib/libtbb.12.dylib", "sha256": "1b0bcc0747dc23a809d1db03f35ac8423c55f6f1fd89b164da348a3c2c0a1e63", "bytes": 483856, "link": "libtbb.12.19.dylib"},
                {"path": "doc/LICENSE.txt", "sha256": "cfc7749b96f63bd31c3c42b5c471bf756814053e847c10f3eb003417bc523d30", "bytes": 11358},
                {"path": "doc/third-party-programs.txt", "sha256": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f", "bytes": 34574},
                {"path": "doc/third-party-programs-oneTBB.txt", "sha256": "1634857eb058dce5278c57a832b8974190785145f4be9acdbdb511f3a0c4091c", "bytes": 11631},
            ],
        },
        "x86_64-pc-windows-msvc": {
            "archive": "oidn-2.5.1.x64.windows.zip",
            "archive_sha256": "f11f91bc072a5e3a564515724cb72ab8fcfbc445c84a84c197ff9b16cc01396f",
            "archive_bytes": 56619412,
            "folder": "oidn-2.5.1.x64.windows",
            "library_dir": "bin",
            "library": "bin/OpenImageDenoise.dll",
            "libraries_found_by": "the DLL's own folder (LoadLibraryEx with LOAD_WITH_ALTERED_SEARCH_PATH); the core loads the device modules from its own folder",
            "minimum_os": "Windows 10 x64 with the Visual C++ 2015-2022 runtime (VCRUNTIME140_1.dll)",
            "system_libraries_needed": ["KERNEL32.dll", "MSVCP140.dll", "VCRUNTIME140.dll", "VCRUNTIME140_1.dll", "api-ms-win-crt-*.dll", "nvcuda.dll (CUDA device only)", "amdhip64 (HIP device only)"],
            "files": [
                {"path": "bin/OpenImageDenoise.dll", "sha256": "64ceb78b1e10342a5323ead6f346d7f2b2e1c69fe17c399bebbcef3df26bed16", "bytes": 190384},
                {"path": "bin/OpenImageDenoise_core.dll", "sha256": "18557e4424297ed892f2a0285dd565ec9065234a84bac1b84d16fd995371a422", "bytes": 50634160},
                {"path": "bin/OpenImageDenoise_device_cpu.dll", "sha256": "e22617f115ae4056c3417983545aebed1d75ac7c1baca086c39d18a84bf47d78", "bytes": 663984},
                {"path": "bin/OpenImageDenoise_device_cuda.dll", "sha256": "2216a1f96ae5c1c0b0a879b6a1f6c5fdaee409473dafb96751b1c27c29d321ba", "bytes": 3251632},
                {"path": "bin/OpenImageDenoise_device_hip.dll", "sha256": "8eeca7e5d2a1a07e48d1b7d52821c1d3fb7b51a6a87decfa400545250e1b1385", "bytes": 14472624},
                {"path": "bin/tbb12.dll", "sha256": "454ea95817cd33b837540bbfe21f6bf415f6fbf2ad712c2353896d17492e763d", "bytes": 352144},
                {"path": "doc/LICENSE.txt", "sha256": "3ddf9be5c28fe27dad143a5dc76eea25222ad1dd68934a047064e56ed2fa40c5", "bytes": 11560},
                {"path": "doc/third-party-programs.txt", "sha256": "43905db59c86bc1de8cee0f24878d9a127c319d87c57f53f68d904043eefe98f", "bytes": 34574},
                {"path": "doc/third-party-programs-oneTBB.txt", "sha256": "c4e2b169bc786e478a914aea11f19f2ef4c0985c1b61e2154e8deb42b92591b6", "bytes": 11828},
            ],
        },
    },
}

router = APIRouter(prefix="/api/denoise", tags=["denoise"])


def oidn_dir() -> Path:
    return cache_dir() / "formshot" / "oidn"


def sources(archive: str) -> list[str]:
    mirror = os.environ.get("FORMSHOT_OIDN_RELEASE_URL", "").strip().rstrip("/")
    if mirror:
        return [f"{mirror}/{archive}"]
    return [f"{BASE}/{TAG}/{archive}", f"{UPSTREAM}/{archive}"]


def target_of(triple: str) -> dict:
    target = RECORD["targets"].get(triple)
    if not isinstance(target, dict):
        have = ", ".join(sorted(RECORD["targets"])) or "none"
        raise FetchError(f"Open Image Denoise {RELEASE} has no build for this computer ({triple}); it has {have}. Nothing was downloaded.")
    return target


def published() -> dict:
    triple = host_triple()
    out = {"tag": TAG, "release": RELEASE, "triple": triple, "licence": RECORD["licence"]}
    try:
        target = target_of(triple)
    except FetchError as error:
        out.update(available=False, reason=str(error))
        return out
    files = target["files"]
    out.update(
        available=True,
        archive=target["archive"],
        archive_bytes=target["archive_bytes"],
        sources=sources(target["archive"]),
        files=len(files),
        bytes=sum(int(f["bytes"]) for f in files if not f.get("link")),
        minimum_os=target["minimum_os"],
    )
    return out


def safe_rel(rel: str) -> str:
    parts = Path(rel).parts
    if not rel or rel.startswith(("/", "\\")) or ".." in parts or ":" in rel or "\\" in rel:
        raise FetchError(f"The record names an unsafe path {rel!r}. Nothing was installed.")
    return rel


def fetch_archive(target: dict, work: Path, report) -> Path:
    archive = target["archive"]
    bundle = work / archive
    reasons = []
    for url in sources(archive):
        report("download", 0.0, f"Downloading {archive}.")
        try:
            _, got = download(url, bundle, lambda done, total: report("download", done / total if total else 0.0, f"Downloading {archive}."), timeout=120.0)
        except FetchError as error:
            reasons.append(str(error))
            report("download", 0.0, f"{error} Trying the next source.")
            continue
        if got == target["archive_sha256"] and bundle.stat().st_size == int(target["archive_bytes"]):
            return bundle
        reasons.append(f"{url} does not match the SHA-256 this FormShot pins for {archive}.")
    bundle.unlink(missing_ok=True)
    raise FetchError(" ".join(reasons) + " Nothing was installed.")


def copy_member(source, dest: Path) -> tuple[str, int]:
    digest = hashlib.sha256()
    size = 0
    with dest.open("wb") as out:
        for block in iter(lambda: source.read(CHUNK), b""):
            digest.update(block)
            size += len(block)
            out.write(block)
    return digest.hexdigest(), size


def unpack(bundle: Path, target: dict, tree: Path, report) -> None:
    folder = target["folder"]
    files = target["files"]
    wanted = {f"{folder}/{safe_rel(f['path'])}": f for f in files}
    if bundle.name.endswith(".zip"):
        with zipfile.ZipFile(bundle) as z:
            members = {i.filename: i for i in z.infolist() if not i.is_dir()}
            opener = lambda name: z.open(members[name])
            kinds = {name: "file" for name in members}
            links = {}
            run_unpack(wanted, files, tree, members, kinds, links, opener, report)
        return
    with tarfile.open(bundle) as t:
        members = {m.name: m for m in t.getmembers()}
        kinds = {n: ("link" if m.issym() else "file" if m.isfile() else "other") for n, m in members.items()}
        links = {n: m.linkname for n, m in members.items() if m.issym()}
        opener = lambda name: t.extractfile(members[name])
        run_unpack(wanted, files, tree, members, kinds, links, opener, report)


def run_unpack(wanted: dict, files: list, tree: Path, members: dict, kinds: dict, links: dict, opener, report) -> None:
    for i, (name, entry) in enumerate(wanted.items()):
        report("unpack", i / len(wanted), f"Unpacking {entry['path']}.")
        if name not in members:
            raise FetchError(f"{entry['path']} is not in the archive. Nothing was installed.")
        dest = tree / entry["path"]
        dest.parent.mkdir(parents=True, exist_ok=True)
        link = entry.get("link")
        if link:
            if kinds.get(name) != "link" or links.get(name) != link or "/" in link or "\\" in link:
                raise FetchError(f"{entry['path']} is not the link the record describes. Nothing was installed.")
            os.symlink(link, dest)
            continue
        if kinds.get(name) != "file":
            raise FetchError(f"{entry['path']} is not a plain file in the archive. Nothing was installed.")
        with opener(name) as source:
            digest, size = copy_member(source, dest)
        if digest != entry["sha256"] or size != int(entry["bytes"]):
            raise FetchError(f"{entry['path']} does not match the SHA-256 in the record. Nothing was installed.")
    verify_tree(tree, files)


def verify_tree(tree: Path, files: list) -> None:
    expected = {safe_rel(f["path"]): f for f in files}
    present = {p.relative_to(tree).as_posix() for p in tree.rglob("*") if p.is_file() or p.is_symlink()}
    extra = sorted(present - set(expected))
    if extra:
        raise FetchError(f"{extra[0]} is in the install but not in the record. Nothing was installed.")
    for rel, entry in expected.items():
        path = tree / rel
        if rel not in present or not path.is_file():
            raise FetchError(f"{rel} is missing from the install. Nothing was installed.")
        if bool(entry.get("link")) != path.is_symlink():
            raise FetchError(f"{rel} is not what the record describes. Nothing was installed.")
        if path.is_symlink():
            try:
                path.resolve().relative_to(tree.resolve())
            except (OSError, ValueError):
                raise FetchError(f"{rel} points outside the install. Nothing was installed.") from None
        if sha256_file(path) != entry["sha256"]:
            raise FetchError(f"{rel} does not match the SHA-256 in the record. Nothing was installed.")


def install(report=print) -> Path:
    triple = host_triple()
    report("record", 0.0, f"Checking the record of {TAG} for {triple}.")
    target = target_of(triple)
    root = oidn_dir()
    root.mkdir(parents=True, exist_ok=True)
    for stale in root.glob(".fetch-*"):
        if stale.is_dir() and time.time() - stale.stat().st_mtime > 3600:
            shutil.rmtree(stale, ignore_errors=True)
    work = Path(tempfile.mkdtemp(prefix=".fetch-", dir=root))
    try:
        bundle = fetch_archive(target, work, report)
        tree = work / "t"
        tree.mkdir()
        try:
            unpack(bundle, target, tree, report)
        except (tarfile.TarError, zipfile.BadZipFile, OSError) as error:
            raise FetchError(f"{target['archive']} could not be unpacked ({error}). Nothing was installed.") from None
        bundle.unlink()
        report("verify", 1.0, "Every file matches the record.")
        destination = root / TAG
        if destination.exists():
            os.replace(destination, work / "old")
        os.replace(tree, destination)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    report("done", 1.0, f"{TAG} is installed in {destination}.")
    return destination


def installed() -> list[dict]:
    root = oidn_dir()
    out = []
    if root.is_dir():
        for folder in sorted(p for p in root.iterdir() if p.is_dir() and not p.name.startswith(".")):
            found = next((folder / sub / name for sub in ("lib", "bin") for name in LIBRARIES if (folder / sub / name).is_file()), None)
            if found is not None:
                out.append({"tag": folder.name, "path": str(found)})
    return out


_lock = threading.Lock()
_job = {"state": "idle", "stage": "", "fraction": 0.0, "message": "", "tag": TAG}


def _set(state: str, stage: str, fraction: float, message: str) -> None:
    with _lock:
        _job.update(state=state, stage=stage, fraction=round(max(0.0, min(1.0, fraction)), 4), message=message, at=time.time())
        snapshot = dict(_job)
    try:
        from app.agent import events

        events.publish("denoise.oidn", **snapshot)
    except Exception:
        pass


def _run() -> None:
    last = {"at": 0.0, "stage": ""}

    def report(stage: str, fraction: float, message: str) -> None:
        now = time.monotonic()
        if stage != last["stage"] or now - last["at"] > 0.25 or fraction >= 1.0:
            last.update(at=now, stage=stage)
            _set("done" if stage == "done" else "running", stage, fraction, message)

    try:
        install(report)
    except FetchError as error:
        _set("failed", "", 0.0, str(error))
    except Exception as error:
        _set("failed", "", 0.0, f"Open Image Denoise could not be installed ({error}). Nothing was installed.")


def engine_status(probe: bool = False) -> dict:
    try:
        from app.engine import EngineError, EngineUnavailable, engine

        try:
            return engine.dispatch("denoise.oidn_status", {"probe": True} if probe else {})
        except (EngineError, EngineUnavailable) as error:
            return {"found": False, "reason": f"The engine could not be asked ({error})."}
    except Exception as error:
        return {"found": False, "reason": f"The engine could not be asked ({error})."}


def status(probe: bool = False) -> dict:
    with _lock:
        job = dict(_job)
    return {
        "engine": engine_status(probe),
        "published": published(),
        "installed": installed(),
        "cache": str(oidn_dir()),
        "fetch": job,
    }


@router.get("/oidn")
async def oidn_status(probe: bool = False) -> dict:
    return await run_in_threadpool(status, probe)


@router.post("/oidn/fetch")
async def oidn_fetch(request: Request) -> dict:
    window_key.require(request)
    android.refuse_http(android.DOWNLOADS.format(what="The Open Image Denoise download"))
    try:
        target_of(host_triple())
    except FetchError as error:
        raise HTTPException(409, str(error)) from None
    with _lock:
        if _job["state"] == "running":
            return {"started": False, "fetch": dict(_job)}
        _job.update(state="running", stage="record", fraction=0.0, message="Starting.")
    threading.Thread(target=_run, name="oidn-fetch", daemon=True).start()
    with _lock:
        return {"started": True, "fetch": dict(_job)}


def main(argv: list[str]) -> int:
    command = argv[0] if argv else "fetch"
    if command == "status":
        print(json.dumps({"published": published(), "installed": installed(), "cache": str(oidn_dir())}, indent=2))
        return 0
    if command != "fetch":
        print("usage: oidn [fetch|status]", file=sys.stderr)
        return 2
    shown = {"key": None}

    def report(stage: str, fraction: float, message: str) -> None:
        key = (stage, int(fraction * 10), message) if stage == "download" else (stage,)
        if key == shown["key"]:
            return
        shown["key"] = key
        print(f"[formshot] {stage:8} {fraction * 100:5.1f}%  {message}", flush=True)

    try:
        where = install(report)
    except FetchError as error:
        print(f"[formshot] error: {error}", file=sys.stderr)
        return 1
    library = target_of(host_triple())["library"]
    print(f"[formshot] Open Image Denoise ready: {where / library}")
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
