"""Export models to several formats in one go.

./formshot script python/examples/batch_export.py [MODEL or FOLDER ...] [--formats glb,usdz,obj] [--out FOLDER] [--picture]

With model files or folders, each model is opened as its own document and exported; with none, the open document is.
Files go to the agent output folder unless --out is given; --picture also renders a small preview picture of each.
Opening a model replaces the open document: save your work first.
"""

import argparse
import sys
from pathlib import Path

import formshot

MODELS = {".fshot", ".glb", ".gltf", ".obj", ".stl", ".ply", ".3mf", ".fbx", ".step", ".stp", ".iges", ".igs", ".usd", ".usda", ".usdc", ".usdz"}


def sources(given: list[Path]) -> list[Path]:
    found = []
    for path in given:
        if path.is_dir():
            found += sorted(p for p in path.iterdir() if p.suffix.lower() in MODELS)
        elif path.is_file():
            found.append(path)
        else:
            print(f"skipped {path}: not a file or folder", file=sys.stderr)
    return found


def export(fs, stem: str, options) -> int:
    failed = 0
    for fmt in options.formats:
        target = options.out / fmt / f"{stem}.{fmt}"
        target.parent.mkdir(parents=True, exist_ok=True)
        try:
            reply = fs.export.model(path=str(target), format=fmt)
        except formshot.CommandError as error:
            print(f"  {fmt}: failed: {error.message} [{error.code}]")
            failed += 1
            continue
        warnings = reply.get("warnings") or [] if isinstance(reply, dict) else []
        print(f"  {fmt}: {target}" + (f" ({len(warnings)} warning(s))" if warnings else ""))
        for line in warnings:
            print(f"    {line if isinstance(line, str) else line.get('message', line)}")
    if options.picture:
        target = options.out / "png" / f"{stem}.png"
        target.parent.mkdir(parents=True, exist_ok=True)
        fs.render.still(path=str(target), width=640, height=360, samples=options.samples)
        print(f"  picture: {target}")
    return failed


def main() -> None:
    parser = argparse.ArgumentParser(description="Export models to several formats in one go.")
    parser.add_argument("models", nargs="*", type=Path)
    parser.add_argument("--formats", default="glb,usdz,obj")
    parser.add_argument("--out", type=Path)
    parser.add_argument("--picture", action="store_true")
    parser.add_argument("--samples", type=int, default=32)
    options = parser.parse_args()
    options.formats = [f.strip().lower().lstrip(".") for f in options.formats.split(",") if f.strip()]
    options.out = (options.out or formshot.agent_output(make=True) / "exports").resolve()

    fs = formshot.connect(name="batch export")
    known = set()
    for entry in fs.export.formats().get("formats") or []:
        known.add(entry.get("format") or entry.get("id") or entry.get("name"))
        known.update(e.lstrip(".") for e in entry.get("extensions") or [])
    unknown = [f for f in options.formats if known and f not in known]
    if unknown:
        parser.error(f"FormShot does not export {', '.join(unknown)} (it writes {', '.join(sorted(k for k in known if k))})")

    failed = 0
    models = sources(options.models)
    if not options.models:
        title = (fs.scene.summary().get("document") or {}).get("title") or "document"
        print(f"{title}:")
        failed += export(fs, title, options)
    for model in models:
        print(f"{model.name}:")
        try:
            fs.file.open(path=str(model.resolve()))
        except formshot.CommandError as error:
            print(f"  could not open: {error.message} [{error.code}]")
            failed += 1
            continue
        failed += export(fs, model.stem, options)
    print(f"Done: {options.out}" + (f", {failed} failure(s)" if failed else ""))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
