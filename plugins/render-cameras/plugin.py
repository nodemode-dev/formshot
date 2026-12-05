import os
import re

from formshot.plugin import Plugin

p = Plugin()
settings = {"folder": "", "width": 1280, "samples": 64}


def target_folder():
    folder = settings["folder"]
    if not folder:
        home = os.environ.get("FORMSHOT_HOME") or os.path.expanduser("~")
        folder = os.path.join(home, ".formshot", "agent-output")
    os.makedirs(folder, exist_ok=True)
    return folder


def render_all():
    summary = p.client.call("scene.summary", {})
    cameras = summary["cameras"]
    active = next(c["index"] for c in cameras if c["active"])
    title = re.sub(r"[^A-Za-z0-9._-]+", "-", summary["document"]["title"]).strip("-") or "scene"
    folder = target_folder()
    written = []
    try:
        for camera in cameras:
            name = re.sub(r"[^A-Za-z0-9._-]+", "-", camera["name"]).strip("-") or "camera"
            path = os.path.join(folder, f"{title}-{camera['index'] + 1:02d}-{name}.png")
            width = int(settings["width"])
            p.set_panel("render-cameras", {"status": f"Rendering {camera['name']}"})
            p.client.call("camera.set_active", {"index": camera["index"]})
            p.client.call("render.still", {
                "path": path,
                "width": width,
                "height": max(1, round(width / camera["aspect"])),
                "samples": int(settings["samples"]),
            })
            written.append(path)
    finally:
        p.client.call("camera.set_active", {"index": active})
    p.set_panel("render-cameras", {"status": f"{len(written)} pictures in {folder}"})
    p.toast(f"Rendered {len(written)} cameras to {folder}")
    p.log("\n".join(written))


@p.command("render")
def render(ctx):
    render_all()


@p.panel("render-cameras")
def panel(change):
    settings.update({k: v for k, v in change.get("values", {}).items() if k in settings})
    if change.get("field") == "render":
        render_all()


p.run()
