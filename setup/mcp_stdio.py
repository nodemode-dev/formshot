#!/usr/bin/env python3
import os
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "mcp"))

import server  # noqa: E402

_started = False


def start_service() -> bool:
    global _started
    if _started or server.env("MCP_AUTOSTART", "1") == "0" or server.env("SERVICE"):
        return False
    _started = True
    command = "serve" if os.path.isfile(os.path.join(ROOT, "frontend", "dist", "index.html")) else "backend"
    path = os.path.join(tempfile.gettempdir(), "formshot-service.log")
    with open(path, "ab") as out:
        server.log(f"starting the service (./formshot {command}); its log: {path}")
        launcher = os.path.join(ROOT, "formshot.bat" if os.name == "nt" else "formshot")
        subprocess.Popen([launcher, command], cwd=ROOT, stdin=subprocess.DEVNULL, stdout=out, stderr=out,
                         start_new_session=(os.name != "nt"), creationflags=(0x208 if os.name == "nt" else 0))
    probe = server.SERVICE + "/api/health"
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    for _ in range(120):
        time.sleep(0.5)
        try:
            with opener.open(probe, timeout=2) as r:
                if r.status == 200:
                    return True
        except (urllib.error.URLError, OSError):
            continue
    return False


if __name__ == "__main__":
    server.serve(start_service)
