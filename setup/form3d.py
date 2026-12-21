"""Fetches the form3d pack the engine builds against, checks it against native/form3d.json and unpacks it to vendor/."""

import hashlib
import json
import os
import shutil
import sys
import tarfile
import tempfile
import urllib.request

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RECORD = os.path.join(REPO, "native", "form3d.json")
VENDOR = os.path.join(REPO, "vendor")
ENV = "FORM3D_ARCHIVE"


def say(text: str) -> None:
    print(f"[formshot] {text}", flush=True)


def load_record() -> dict:
    with open(RECORD, encoding="utf-8") as handle:
        record = json.load(handle)
    for key in ("version", "asset", "url", "sha256"):
        if not isinstance(record.get(key), str) or not record[key]:
            raise SystemExit(f"[formshot] error: {RECORD} has no {key}")
    return record


def digest(path: str) -> str:
    sha = hashlib.sha256()
    with open(path, "rb") as handle:
        for block in iter(lambda: handle.read(1 << 20), b""):
            sha.update(block)
    return sha.hexdigest()


def installed(target: str, record: dict) -> bool:
    stamp = os.path.join(target, ".form3d-sha256")
    if not os.path.isfile(stamp):
        return False
    with open(stamp, encoding="utf-8") as handle:
        return handle.read().strip() == record["sha256"]


def download(url: str, into: str) -> None:
    say(f"downloading {url}")
    with urllib.request.urlopen(url, timeout=120) as response, open(into, "wb") as out:
        shutil.copyfileobj(response, out)


def unpack(archive: str, top: str, target: str) -> None:
    staging = tempfile.mkdtemp(prefix=".form3d-", dir=VENDOR)
    try:
        with tarfile.open(archive, "r:") as tar:
            members = tar.getmembers()
            for member in members:
                parts = member.name.split("/")
                if parts[0] != top or ".." in parts or member.name.startswith("/"):
                    raise SystemExit(f"[formshot] error: {member.name} is outside {top}/ in the archive")
                if not (member.isfile() or member.isdir()):
                    raise SystemExit(f"[formshot] error: {member.name} is neither a file nor a folder")
            tar.extractall(staging, members=members, filter="data")
        if os.path.isdir(target):
            shutil.rmtree(target)
        os.replace(os.path.join(staging, top), target)
    finally:
        shutil.rmtree(staging, ignore_errors=True)


def main() -> int:
    record = load_record()
    top = f"form3d-{record['version']}"
    target = os.path.join(VENDOR, top)
    if installed(target, record):
        return 0
    os.makedirs(VENDOR, exist_ok=True)
    local = os.environ.get(ENV, "").strip()
    with tempfile.TemporaryDirectory(dir=VENDOR) as work:
        archive = local or os.path.join(work, record["asset"])
        if local:
            if not os.path.isfile(local):
                say(f"error: {ENV} names {local}, which is not a file")
                return 1
            say(f"using {local} from {ENV}")
        else:
            try:
                download(record["url"], archive)
            except OSError as error:
                say(f"error: could not download {record['asset']}: {error}")
                say(f"set {ENV} to a local copy of {record['asset']} to build without the download")
                return 1
        found = digest(archive)
        if found != record["sha256"]:
            say(f"error: {record['asset']} has SHA-256 {found}, the record says {record['sha256']}; nothing was installed")
            return 1
        unpack(archive, top, target)
    with open(os.path.join(target, ".form3d-sha256"), "w", encoding="utf-8") as handle:
        handle.write(record["sha256"] + "\n")
    say(f"form3d {record['version']} in vendor/{top}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
