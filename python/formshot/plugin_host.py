"""Runs one FormShot plugin: python3 -I plugin_host.py <plugin folder>, JSON lines with the service on stdin and stdout."""
import json
import runpy
import sys
import traceback
from pathlib import Path


def _inside(folder: Path, rel) -> Path | None:
    if not isinstance(rel, str) or not rel or "\\" in rel or rel.startswith("/") or (len(rel) > 1 and rel[1] == ":"):
        return None
    parts = [p for p in rel.split("/") if p not in ("", ".")]
    if not parts or ".." in parts:
        return None
    target = folder.joinpath(*parts).resolve()
    return target if folder in target.parents and target.is_file() else None


def main(argv: list) -> int:
    if len(argv) != 2:
        sys.stderr.write("usage: plugin_host.py <plugin folder>\n")
        return 2
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
    from formshot import plugin as api

    channel = api._take_stdio()
    folder = Path(argv[1]).resolve()
    start = channel.read()
    if not start or start.get("type") != "start":
        api._send({"type": "log", "level": "error", "text": "the service did not send a start message"})
        return 2
    try:
        own = json.loads((folder / "plugin.json").read_text(encoding="utf-8"))
    except (OSError, ValueError) as error:
        api._send({"type": "log", "level": "error", "text": f"plugin.json is not readable: {error}"})
        return 2
    main_file = _inside(folder, own.get("main") if isinstance(own, dict) else None)
    if main_file is None:
        api._send({"type": "log", "level": "error", "text": "main is missing or leaves the plugin folder; nothing was run"})
        return 2
    api._START = start
    sys.path.insert(0, str(folder))
    sys.argv = [str(main_file)]
    try:
        runpy.run_path(str(main_file), run_name="__main__")
        for instance in list(api._INSTANCES):
            instance.run()
        if not api._INSTANCES:
            api._send({"type": "log", "level": "warning", "text": "the plugin made no Plugin(); it has nothing to answer"})
            api._send({"type": "ready"})
            while channel.read() is not None:
                pass
    except SystemExit as stop:
        return stop.code if isinstance(stop.code, int) else 0
    except BaseException:
        api._send({"type": "log", "level": "error", "text": traceback.format_exc().rstrip()})
        return 1
    finally:
        sys.stdout.flush()
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
