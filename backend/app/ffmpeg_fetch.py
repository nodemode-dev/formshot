"""The Form family's ffmpeg (0.9.0): the build FormShot pins, and installing it on request into the folder every Form
app shares (`<data>/formcut-binaries/ffmpeg-<release>`, named exactly as the other Form apps name it), so a build
another Form app downloaded is used and one FormShot downloads is shared. Every file is checked against the SHA-256
recorded here before anything is installed. Nothing is downloaded on startup; the engine finds the folder itself
and runs ffmpeg as a separate program.

The pins are copied from formai-binaries' ffmpeg-licence.json (release 7.1.5-2, record written 2026-09-22): each
target's files with their SHA-256 and size, and the two licence documents."""

import os
import shutil
import sys
import tarfile
import tempfile
import time
from pathlib import Path
from urllib.parse import quote

from app.routers.cad import FetchError, download, host_triple, sha256_file

RELEASE = "7.1.5-2"
FFMPEG = "7.1.5"
LICENCE = "LGPL-2.1-or-later"
SOURCE_URL = "https://ffmpeg.org/releases/ffmpeg-7.1.5.tar.xz"
SOURCE_SHA256 = "de668509caf9e35e3cd162473441fdb29538c6d96ed080292b3cf9e6fc5d558f"
BASES = (
    "https://github.com/nodemode-dev/formai-binaries/releases/download",
    "https://github.com/nodemode-dev/formcut-binaries/releases/download",
)
MIRROR_ENV = "FORMCUT_FFMPEG_RELEASE"

DOCUMENTS = {
    "LGPL-2.1.txt": "246041b6ecf9bc32d718a62c57877c78b5eb397b6467e74ed7ae2626ab189c30",
    "THIRD-PARTY-NOTICES.txt": "b0e7f25e1c096dd262c7d0253641008cdc5203a1c36cf419aed62b252ead7c1b",
}

FILES = {
    "aarch64-apple-darwin": (
        ("ffmpeg-aarch64-apple-darwin", "58821a3cc7409caa3e54571584fc89f3b336fde5fa0b2dc72598d94a64ed2db4", 370688),
        ("ffprobe-aarch64-apple-darwin", "5e3358b2fdab1130588a7348e46654e265e19da844a1d9995d3edd92e9cc2370", 267568),
        ("lib-aarch64-apple-darwin/libavcodec.61.dylib", "5d162dc69f296070db400bc29710f138dd28a80ebfa4d5e195607bd4cdfd5672", 15823520),
        ("lib-aarch64-apple-darwin/libavdevice.61.dylib", "e3d2eea06a53a4553c0663470a18362c245b58ff87038eccc34c46f09523188e", 114688),
        ("lib-aarch64-apple-darwin/libavfilter.10.dylib", "046cf48af9a34ec8dce1781a8c87b585650d70369f734d7f081060ec6d0e94a9", 3927248),
        ("lib-aarch64-apple-darwin/libavformat.61.dylib", "75f42a9bab8815ea69ba63237ac17ab92a863a76a3367d02b7fd949234060e8b", 2473744),
        ("lib-aarch64-apple-darwin/libavutil.59.dylib", "78ed8424177581aef4e55302631057e86f9fe6e47f615bb5aeacef18a9e98c83", 722384),
        ("lib-aarch64-apple-darwin/libswresample.5.dylib", "47176afc562ea09b9c07c6f5382af3733645d767bb31cd9fa632d2882e90207e", 136128),
        ("lib-aarch64-apple-darwin/libswscale.8.dylib", "64c454dfd1ad035876e9cd1235c1e901ca36493bdce6b08fb4aa4fa1bd8455d5", 794560),
    ),
    "x86_64-apple-darwin": (
        ("ffmpeg-x86_64-apple-darwin", "286c5a054124386e074589a296da40fbc3870bc82a06faec8a18713ff34c169a", 348256),
        ("ffprobe-x86_64-apple-darwin", "661bce6e4cfa012b9f318791b3ab1e7a2248326a904eacf610866cacabf65dd6", 240288),
        ("lib-x86_64-apple-darwin/libavcodec.61.dylib", "7d3ae2916e6a89fdd01093f795144f18d2cf91355b2bdc7f19cb913a4cc90565", 19839872),
        ("lib-x86_64-apple-darwin/libavdevice.61.dylib", "842e9c16442d8dd4bfc47885743c71c99bd5a59120e1d17d9d4ad3aea8868457", 90592),
        ("lib-x86_64-apple-darwin/libavfilter.10.dylib", "ecee537500a9b50712ea714dc2fdd764a412764ea23bb557768b6d8f6a48061b", 4637920),
        ("lib-x86_64-apple-darwin/libavformat.61.dylib", "c65ef7cb0dd65b4d1448fd9bfe8d93de101a83a51d583029495339e3dcd3f368", 2394432),
        ("lib-x86_64-apple-darwin/libavutil.59.dylib", "485c43b7cd2d993653e035742ee81e2ce668bb588abe9f5bd8aa9a76d7c08031", 855536),
        ("lib-x86_64-apple-darwin/libswresample.5.dylib", "d1d9539ebeb0f23880a8a7438fc4620ab74b1703bb56a0374548324d677b4e2c", 149952),
        ("lib-x86_64-apple-darwin/libswscale.8.dylib", "6bcdceb425989d0afb7291611b2a2322858c14c29fc5091f1b0f9122492889e2", 1061056),
    ),
    "x86_64-unknown-linux-gnu": (
        ("ffmpeg-x86_64-unknown-linux-gnu", "3d69dc24197a0d22cbc14228438c4ab9ff467dd24e45010841f30efb0ea610f1", 383392),
        ("ffprobe-x86_64-unknown-linux-gnu", "d960b1e97d28eef08abdc461699fc250e4d751761b513e26a2e73955259970ba", 215968),
        ("lib-x86_64-unknown-linux-gnu/libavcodec.so.61", "a055665593e70140f9392e7162766827c580282fc169697cb0788be10636d287", 17711648),
        ("lib-x86_64-unknown-linux-gnu/libavdevice.so.61", "e079c97aa5c81d6112e2d4b69a8dd2f843663094d1849b4f23781501ba9b45e8", 77296),
        ("lib-x86_64-unknown-linux-gnu/libavfilter.so.10", "0f44b5565e3ae3d5a9d27fa6e2ff2e2ea6c6dd14dcfa2f3a60e7d0782ffebb47", 4519256),
        ("lib-x86_64-unknown-linux-gnu/libavformat.so.61", "86527012dc434a83823808453da66472df3c859b763854ad2573b922fea4f27c", 2733424),
        ("lib-x86_64-unknown-linux-gnu/libavutil.so.59", "4c65e32eb4f806633ff9370013f3c649a0c849c133d595bfa3a9490f6771bd89", 1067936),
        ("lib-x86_64-unknown-linux-gnu/libdrm.so.2", "cdce5fe2f157f623f90e6ff3bd99e74d46568b6d9afcd0c9eecc8e3d41bfeb2f", 330504),
        ("lib-x86_64-unknown-linux-gnu/libswresample.so.5", "b41ebec6de028e67a1e450f3d3a2ae9a13ba2aaa838c8658b25f0887f417de2e", 125008),
        ("lib-x86_64-unknown-linux-gnu/libswscale.so.8", "7c831badc3a05759bc70bca19a2a500e0eac753b2ff93d540f7360035fbd69c7", 616696),
        ("lib-x86_64-unknown-linux-gnu/libva-drm.so.2", "197d126a11deaefdd24eb0de94d83547f04e0ff39cc7b44b12c15ef61834e300", 50696),
        ("lib-x86_64-unknown-linux-gnu/libva.so.2", "a3a7746c58252d0318dad512fce3b7dea485e49119083f3da8164a7fea4d605c", 814648),
    ),
    "x86_64-pc-windows-msvc": (
        ("ffmpeg-x86_64-pc-windows-msvc.exe", "842ed489ba43db2deb4386f821a583e44765554a335ceb2f52a2ad1828920006", 377344),
        ("ffprobe-x86_64-pc-windows-msvc.exe", "7b6401a2d0f1bb92b0017c3c9a60d99d4530309591614128a249f34ffc7f95d2", 204800),
        ("lib-x86_64-pc-windows-msvc/avcodec-61.dll", "87bd9679bd98d5280341a9f8bc6cf520e66cb05dba5f067fe8e992471724dcec", 17740288),
        ("lib-x86_64-pc-windows-msvc/avdevice-61.dll", "76348cb9eabab6799c70355184623d6b9c11972b1857692ee76866ed4486141a", 137216),
        ("lib-x86_64-pc-windows-msvc/avfilter-10.dll", "479fcde9aded8f3307a1f4292ae7484b67235dd5c6a8d287dd98325e2215019b", 6840320),
        ("lib-x86_64-pc-windows-msvc/avformat-61.dll", "f17d8f99fb5dbbcb98bec2d860859734c4523b80747b525daaef3eb2f4036d07", 2556928),
        ("lib-x86_64-pc-windows-msvc/avutil-59.dll", "2bd68edeb5507c40d32f36a784ae529b519d6996605ba2739e65e6131e576e1c", 1051648),
        ("lib-x86_64-pc-windows-msvc/swresample-5.dll", "5bfdf8dba05ca916b985ce07532c9f03e59f0777d1fd2d1cafe65dd88e5a0a06", 123392),
        ("lib-x86_64-pc-windows-msvc/swscale-8.dll", "0231c1f6eedbdbdcf06a964c28d25d1a1f214f5860494901d52fa2fc2aa851f9", 650752),
    ),
}


def windows() -> bool:
    return sys.platform.startswith("win")


def data_dir() -> Path:
    if sys.platform == "darwin":
        return Path.home() / "Library" / "Application Support"
    if windows():
        return Path(os.environ.get("LOCALAPPDATA") or Path.home() / "AppData" / "Local")
    xdg = os.environ.get("XDG_DATA_HOME", "").strip()
    return Path(xdg) if xdg else Path.home() / ".local" / "share"


def family_root() -> Path:
    return data_dir() / "formcut-binaries"


def folder() -> Path:
    return family_root() / f"ffmpeg-{RELEASE}"


def program_name(triple: str | None = None) -> str:
    return f"ffmpeg-{triple or host_triple()}" + (".exe" if windows() else "")


def archive_name(triple: str | None = None) -> str:
    return f"ffmpeg-lgpl-{RELEASE}-{triple or host_triple()}.tar.gz"


def pins(triple: str | None = None) -> tuple:
    triple = triple or host_triple()
    found = FILES.get(triple)
    if not found:
        raise FetchError(f"The Form family's ffmpeg {RELEASE} has no build for this computer ({triple}); it has {', '.join(sorted(FILES))}. Nothing was downloaded.")
    return found


def sources() -> list[str]:
    mirror = os.environ.get(MIRROR_ENV, "").strip()
    if mirror:
        if "://" not in mirror:
            mirror = "file://" + quote(str(Path(mirror).expanduser().resolve()))
        return [f"{mirror.rstrip('/')}/{archive_name()}"]
    return [f"{base}/ffmpeg-{RELEASE}/{archive_name()}" for base in BASES]


def safe_rel(rel: str) -> str:
    parts = Path(rel).parts
    if not rel or rel.startswith(("/", "\\")) or ".." in parts or ":" in rel or "\\" in rel:
        raise FetchError(f"The record names an unsafe path {rel!r}. Nothing was installed.")
    return rel


def expected() -> dict[str, tuple[str, int | None]]:
    out: dict[str, tuple[str, int | None]] = {safe_rel(path): (digest, size) for path, digest, size in pins()}
    out.update({name: (digest, None) for name, digest in DOCUMENTS.items()})
    return out


def check_file(path: Path, rel: str, digest: str, size: int | None) -> None:
    if path.is_symlink() or not path.is_file():
        raise FetchError(f"{rel} is not a plain file. Nothing was installed.")
    if size is not None and path.stat().st_size != size:
        raise FetchError(f"{rel} is {path.stat().st_size} bytes, the record says {size}. Nothing was installed.")
    if sha256_file(path) != digest:
        raise FetchError(f"{rel} does not match the SHA-256 in the record. Nothing was installed.")


def verify(tree: Path, report=None) -> None:
    want = expected()
    for i, (rel, (digest, size)) in enumerate(want.items()):
        if report:
            report("verify", i / len(want), f"Checking {rel}.")
        check_file(tree / rel, rel, digest, size)


def package_root(unpacked: Path) -> Path:
    first = pins()[0][0]
    for hit in unpacked.rglob(first):
        if hit.is_file() and not hit.is_symlink():
            return hit.parent
    raise FetchError(f"The archive has no {first}. Nothing was installed.")


def unpack(bundle: Path, work: Path, report) -> Path:
    report("unpack", 0.0, f"Unpacking {bundle.name}.")
    unpacked = work / "archive"
    try:
        with tarfile.open(bundle) as t:
            t.extractall(unpacked, filter="data")
    except (tarfile.TarError, OSError) as error:
        raise FetchError(f"{bundle.name} could not be unpacked ({error}). Nothing was installed.") from None
    root = package_root(unpacked)
    verify(root, report)
    staged = work / "staged"
    for rel in expected():
        (staged / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(root / rel, staged / rel)
    for path, _, _ in pins():
        if not path.startswith("lib-") and not windows():
            (staged / path).chmod(0o755)
    verify(staged)
    return staged


def install(report=print) -> Path:
    triple = host_triple()
    report("record", 0.0, f"Checking the record of ffmpeg {RELEASE} for {triple}.")
    pins(triple)
    root = family_root()
    root.mkdir(parents=True, exist_ok=True)
    for stale in root.glob(".formshot-fetch-*"):
        if stale.is_dir() and time.time() - stale.stat().st_mtime > 3600:
            shutil.rmtree(stale, ignore_errors=True)
    work = Path(tempfile.mkdtemp(prefix=".formshot-fetch-", dir=root))
    destination = folder()
    try:
        bundle = work / archive_name(triple)
        reasons = []
        staged = None
        for url in sources():
            report("download", 0.0, f"Downloading {bundle.name}.")
            try:
                download(url, bundle, lambda done, total: report("download", done / total if total else 0.0, f"Downloading {bundle.name}."), timeout=120.0)
                staged = unpack(bundle, work, report)
                break
            except FetchError as error:
                reasons.append(f"{url}: {error}")
                shutil.rmtree(work / "archive", ignore_errors=True)
                shutil.rmtree(work / "staged", ignore_errors=True)
                report("download", 0.0, f"{error} Trying the next source.")
        if staged is None:
            raise FetchError(" ".join(reasons) if reasons else "No source was tried. Nothing was installed.")
        if destination.exists():
            os.replace(destination, work / "old")
        os.replace(staged, destination)
    finally:
        shutil.rmtree(work, ignore_errors=True)
    report("done", 1.0, f"ffmpeg {RELEASE} is installed in {destination}.")
    return destination


def installed() -> dict:
    where = folder()
    program = where / program_name()
    out = {"release": RELEASE, "folder": str(where), "program": str(program), "present": program.is_file()}
    others = sorted(p.name.removeprefix("ffmpeg-") for p in family_root().glob("ffmpeg-*") if p.is_dir() and p != where) if family_root().is_dir() else []
    out["other_releases"] = others
    return out


def published() -> dict:
    triple = host_triple()
    out = {"release": RELEASE, "ffmpeg": FFMPEG, "triple": triple, "licence": LICENCE, "source": {"url": SOURCE_URL, "sha256": SOURCE_SHA256}}
    try:
        files = pins(triple)
    except FetchError as error:
        out.update(available=False, reason=str(error))
        return out
    out.update(available=True, archive=archive_name(triple), sources=sources(), files=len(files) + len(DOCUMENTS), bytes=sum(size for _, _, size in files))
    return out
