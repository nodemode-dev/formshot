"""Render one picture per saved camera.

./formshot script python/examples/render_every_camera.py [--out FOLDER] [--width W] [--height H] [--samples N]

Pictures are named after the cameras and go to the agent output folder unless --out is given.
The active camera is put back afterwards.
"""

import argparse
import re
import time
from pathlib import Path

import formshot


def slug(text: str) -> str:
    return re.sub(r"[^A-Za-z0-9._-]+", "-", text).strip("-") or "camera"


def main() -> None:
    parser = argparse.ArgumentParser(description="Render one picture per saved camera.")
    parser.add_argument("--out", type=Path)
    parser.add_argument("--width", type=int)
    parser.add_argument("--height", type=int)
    parser.add_argument("--samples", type=int)
    parser.add_argument("--format", choices=["png", "exr", "hdr"], default="png")
    options = parser.parse_args()
    options.out = (options.out or formshot.agent_output(make=True) / "cameras").resolve()

    fs = formshot.connect(name="render every camera")
    cameras = fs.scene.summary()["cameras"]
    if not cameras:
        print("The document has no saved cameras.")
        return
    active = next((c["index"] for c in cameras if c.get("active")), 0)
    options.out.mkdir(parents=True, exist_ok=True)
    extra = {k: v for k, v in (("width", options.width), ("height", options.height), ("samples", options.samples)) if v}
    used: set[str] = set()
    try:
        for camera in cameras:
            name = slug(camera.get("name") or f"camera-{camera['index']}")
            while name in used:
                name += "-" + str(camera["index"])
            used.add(name)
            path = options.out / f"{name}.{options.format}"
            fs.camera.set_active(index=camera["index"])
            began = time.monotonic()
            fs.render.still(path=str(path), **extra)
            print(f"{camera.get('name')}: {path} ({time.monotonic() - began:.1f} s)")
    finally:
        fs.camera.set_active(index=active)
    print(f"{len(cameras)} picture(s) in {options.out}")


if __name__ == "__main__":
    main()
