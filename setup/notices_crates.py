"""The Rust crates formshot ships, read from the lock files, and their licence files from cargo or the registry cache."""

import glob
import json
import os
import subprocess
import tomllib
from typing import Dict, Iterable, List, Optional, Tuple

LICENCE_PREFIXES = ("LICENSE", "LICENCE", "COPYING", "NOTICE", "COPYRIGHT", "UNLICENSE", "AUTHORS")
TEXTS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "licence_texts")
Crate = Tuple[str, str]


def locked_crates(workspace: str, roots: Iterable[str]) -> List[Crate]:
    """Every registry crate the lock file reaches from the named workspace crates (all targets, build dependencies
    included; a workspace crate's own dev-dependencies are left out). An absent lock file ships nothing."""
    lock = os.path.join(workspace, "Cargo.lock")
    if not os.path.isfile(lock):
        return []
    with open(lock, "rb") as handle:
        packages = tomllib.load(handle).get("package", [])
    versions: Dict[str, List[str]] = {}
    for package in packages:
        versions.setdefault(package["name"], []).append(package["version"])
    by_key = {(p["name"], p["version"]): p for p in packages}
    wanted = set(roots)
    queue = [(p["name"], p["version"]) for p in packages if p["name"] in wanted and "source" not in p]
    seen = set(queue)
    while queue:
        key = queue.pop()
        skip = _dev_only(workspace, key[0]) if "source" not in by_key[key] else set()
        for spec in by_key[key].get("dependencies", []):
            dep = _dependency(spec, versions)
            if dep[0] not in skip and dep not in seen:
                seen.add(dep)
                queue.append(dep)
    return sorted(crate for crate in seen if "source" in by_key[crate])


def _dependency(spec: str, versions: Dict[str, List[str]]) -> Crate:
    parts = spec.split(" ")
    if len(parts) >= 2:
        return parts[0], parts[1]
    return parts[0], versions[parts[0]][0]


def _dev_only(workspace: str, name: str) -> set:
    """The names a workspace crate lists only under dev-dependencies (they are not built into what ships)."""
    for manifest in glob.glob(os.path.join(workspace, "**", "Cargo.toml"), recursive=True):
        if os.sep + "target" + os.sep in manifest:
            continue
        with open(manifest, "rb") as handle:
            data = tomllib.load(handle)
        if data.get("package", {}).get("name") != name:
            continue
        tables = [data] + list(data.get("target", {}).values())
        dev = {dep for table in tables for dep in table.get("dev-dependencies", {})}
        kept = {dep for table in tables for key in ("dependencies", "build-dependencies") for dep in table.get(key, {})}
        return dev - kept
    return set()


def cargo_metadata(workspace: str, offline: bool) -> Dict[Crate, dict]:
    if not os.path.isfile(os.path.join(workspace, "Cargo.toml")):
        return {}
    cargo = os.environ.get("CARGO", "cargo")
    command = [cargo, "metadata", "--format-version", "1", "--locked"] + (["--offline"] if offline else [])
    try:
        done = subprocess.run(command, cwd=workspace, capture_output=True, text=True, check=True, timeout=900)
    except (OSError, subprocess.SubprocessError):
        return {}
    return {(p["name"], p["version"]): p for p in json.loads(done.stdout)["packages"]}


def _registry_manifest(crate: Crate) -> Optional[str]:
    home = os.environ.get("CARGO_HOME", os.path.join(os.path.expanduser("~"), ".cargo"))
    found = glob.glob(os.path.join(home, "registry", "src", "*", f"{crate[0]}-{crate[1]}", "Cargo.toml"))
    return found[0] if found else None


def _from_manifest(path: str) -> dict:
    with open(path, "rb") as handle:
        package = tomllib.load(handle).get("package", {})
    return {"license": package.get("license"), "license_file": package.get("license-file"),
            "repository": package.get("repository"), "manifest_path": path}


def describe(crate: Crate, metadata: Dict[Crate, dict]) -> dict:
    meta = metadata.get(crate)
    if meta is None:
        manifest = _registry_manifest(crate)
        meta = _from_manifest(manifest) if manifest else {}
    folder = os.path.dirname(meta["manifest_path"]) if meta.get("manifest_path") else None
    files = _licence_files(folder, meta.get("license_file")) if folder and os.path.isdir(folder) else []
    state = "files" if files else ("no-files" if folder and os.path.isdir(folder) else "missing")
    vendored = vendored_texts().get(crate) if not files else None
    return {
        "licence": meta.get("license") or (vendored or {}).get("spdx")
        or ("see licence file" if meta.get("license_file") else "unknown here"),
        "source": meta.get("repository") or (vendored or {}).get("repository")
        or f"https://crates.io/crates/{crate[0]}/{crate[1]}",
        "files": vendored["files"] if vendored else files,
        "state": "vendored" if vendored else state,
        "note": vendored["note"] if vendored else "",
    }


def vendored_texts(root: str = TEXTS) -> Dict[Crate, dict]:
    """The licence texts kept in setup/licence_texts for crates whose published crate carries no licence file:
    crate -> its SPDX licence, repository, files (SOURCE.txt left out) and a note naming where the text came from."""
    index = os.path.join(root, "INDEX.json")
    if not os.path.isfile(index):
        return {}
    with open(index, encoding="utf-8") as handle:
        packages = json.load(handle)["packages"]
    found = {}
    for package in packages:
        if package.get("ecosystem") != "crate":
            continue
        folder = os.path.join(root, package["folder"])
        files = []
        for name in sorted(package["files"]):
            if name != "SOURCE.txt":
                with open(os.path.join(folder, name), encoding="utf-8", errors="replace") as handle:
                    files.append((name, handle.read()))
        found[(package["name"], package["version"])] = {
            "spdx": package.get("spdx"), "repository": package.get("repository"), "files": files,
            "note": _vendored_note(package)}
    return found


def _vendored_note(package: dict) -> str:
    source = package["source"]
    where = f"setup/{os.path.basename(TEXTS)}/{package['folder']}/SOURCE.txt"
    urls = ", ".join(source.get("urls", []))
    if source["kind"] == "reconstructed":
        return (f"The published crate carries no licence file and none exists upstream; the text below is reconstructed "
                f"from the SPDX {' and '.join(source['spdx'])} text (spdx/license-list-data {source['spdx_ref']}: "
                f"{urls}) with the holders taken from the {source['holders_from']} ({', '.join(source['holders'])}). "
                f"Details in {where}.")
    later = (f" Files from {', '.join(source['extra_refs'])} were added to the repository after this version."
             if source.get("extra_refs") else "")
    return (f"The published crate carries no licence file; the files below are the upstream licence files from "
            f"{source['repository']} at {source['ref']} ({urls}).{later} Details in {where}.")


def _licence_files(folder: str, named: Optional[str]) -> List[Tuple[str, str]]:
    names = sorted(name for name in os.listdir(folder) if name.upper().startswith(LICENCE_PREFIXES)
                   and os.path.isfile(os.path.join(folder, name)))
    if named and named not in names and os.path.isfile(os.path.join(folder, named)):
        names.append(named)
    files = []
    for name in names:
        with open(os.path.join(folder, name), "r", encoding="utf-8", errors="replace") as handle:
            files.append((name, handle.read()))
    return files
