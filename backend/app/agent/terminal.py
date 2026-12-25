import asyncio
import os
import queue
import shutil
import sys
import threading
import uuid
from collections import deque
from pathlib import Path

from app.agent import agent_lookup, config, events

if os.name == "nt":
    from winpty import PtyProcess
else:
    from ptyprocess import PtyProcessUnicode as PtyProcess

SCROLLBACK = 256 * 1024


class Session:
    def __init__(self, sid: str, title: str, cwd: str, argv: list[str], env: dict, kind: str) -> None:
        self.id = sid
        self.title = title
        self.cwd = cwd
        self.argv = argv
        self.env = env
        self.kind = kind
        self.proc = None
        self.chunks: deque[str] = deque()
        self.size = 0
        self.alive = True
        self.subscribers: dict[asyncio.Queue, asyncio.AbstractEventLoop] = {}
        self.lock = threading.Lock()
        self.gen = 0
        self.cols = 100
        self.rows = 30
        self.on_close: list = []
        self.on_exit: list = []
        self.inbox: queue.SimpleQueue | None = None

    def describe(self) -> dict:
        return {"id": self.id, "title": self.title, "cwd": self.cwd, "tip": self.cwd, "alive": self.alive, "kind": self.kind}

    def keep(self, text: str) -> None:
        with self.lock:
            self.chunks.append(text)
            self.size += len(text)
            while self.size > SCROLLBACK and len(self.chunks) > 1:
                self.size -= len(self.chunks.popleft())

    def scrollback(self) -> str:
        with self.lock:
            return "".join(self.chunks)


SESSIONS: dict[str, Session] = {}
_loop: asyncio.AbstractEventLoop | None = None


async def start() -> None:
    global _loop
    _loop = asyncio.get_running_loop()


async def stop() -> None:
    close_all()


def login_shell() -> list[str]:
    if os.name == "nt":
        comspec = os.environ.get("COMSPEC", "").strip().strip('"')
        if comspec and os.path.isfile(comspec):
            return [comspec]
        return [shutil.which("cmd.exe") or shutil.which("pwsh.exe") or shutil.which("powershell.exe") or "cmd.exe"]
    shell = os.environ.get("SHELL") or shutil.which("bash") or "/bin/sh"
    return [shell, "-l"]


def base_env() -> dict:
    env = dict(os.environ)
    env["TERM"] = "xterm-256color"
    env["COLORTERM"] = "truecolor"
    env["FORMSHOT_TERMINAL"] = "1"
    env["FORMSHOT_SERVICE"] = config.service_url()
    env.pop("FORMSHOT_TAB_TOKEN", None)
    if os.name != "nt" and not getattr(sys, "frozen", False):
        env["PATH"] = str(config.REPO_DIR) + os.pathsep + env.get("PATH", "")
    if getattr(sys, "frozen", False):
        for key in ("LD_LIBRARY_PATH", "DYLD_LIBRARY_PATH"):
            original = env.get(key + "_ORIG")
            if original is None:
                env.pop(key, None)
            else:
                env[key] = original
    return env


def _deliver(q: asyncio.Queue, text: str | None) -> None:
    if text is None or q.qsize() < 4000:
        q.put_nowait(text)


def _send(session: Session, text: str | None) -> None:
    for q, loop in list(session.subscribers.items()):
        if not loop.is_closed():
            loop.call_soon_threadsafe(_deliver, q, text)


def _pump(session: Session, proc, gen: int) -> None:
    while True:
        try:
            text = proc.read(65536)
        except (EOFError, OSError):
            break
        if not text:
            continue
        if session.gen != gen:
            return
        session.keep(text)
        _send(session, text)
    if session.gen != gen:
        return
    session.alive = False
    for done in session.on_exit:
        try:
            done()
        except Exception:
            continue
    _send(session, None)
    events.publish("terminal.exited", terminal=session.describe())


def _spawn(session: Session) -> None:
    where = session.cwd if os.path.isdir(session.cwd) else str(Path.home())
    proc = PtyProcess.spawn(session.argv, cwd=where, env=session.env, dimensions=(session.rows, session.cols))
    session.proc = proc
    session.alive = True
    threading.Thread(target=_pump, args=(session, proc, session.gen), name=f"pty-{session.id}-{session.gen}", daemon=True).start()


def open_session(cwd: str | None = None, cols: int = 100, rows: int = 30, title: str | None = None,
                 argv: list[str] | None = None, env: dict | None = None, kind: str = "shell", banner: str = "", on_exit=None) -> Session:
    where = cwd or str(Path.home())
    if not os.path.isdir(where):
        raise FileNotFoundError(f"No folder {where}")
    sid = uuid.uuid4().hex[:12]
    if kind == "shell":
        env = agent_lookup.shell_env(env or base_env())
    session = Session(sid, title or f"Terminal {len(SESSIONS) + 1}", where, argv or login_shell(), env or base_env(), kind)
    session.cols, session.rows = max(10, cols), max(4, rows)
    if banner:
        session.keep(banner)
    if on_exit is not None:
        session.on_exit.append(on_exit)
    _spawn(session)
    SESSIONS[sid] = session
    events.publish("terminal.opened", terminal=session.describe())
    return session


def restart(sid: str) -> Session:
    session = get(sid)
    old = session.proc
    session.gen += 1
    _stop_feeding(session)
    try:
        old.terminate(force=True)
    except Exception:
        pass
    with session.lock:
        session.chunks.clear()
        session.size = 0
    _send(session, "\x1bc")
    _spawn(session)
    events.publish("terminal.restarted", terminal=session.describe())
    return session


def _feed(proc, inbox: queue.SimpleQueue) -> None:
    while (data := inbox.get()) is not None:
        try:
            proc.write(data)
        except Exception:
            pass


def _stop_feeding(session: Session) -> None:
    with session.lock:
        inbox, session.inbox = session.inbox, None
    if inbox is not None:
        inbox.put(None)


def write(sid: str, data: str) -> None:
    session = get(sid)
    if session.proc is None or not session.alive:
        return
    with session.lock:
        if session.inbox is None:
            session.inbox = queue.SimpleQueue()
            threading.Thread(target=_feed, args=(session.proc, session.inbox), name=f"pty-in-{sid}", daemon=True).start()
        session.inbox.put(data)


def resize(sid: str, cols: int, rows: int) -> None:
    session = get(sid)
    session.cols, session.rows = max(10, cols), max(4, rows)
    if session.alive and session.proc is not None:
        session.proc.setwinsize(session.rows, session.cols)


def close(sid: str) -> None:
    session = SESSIONS.pop(sid, None)
    if session is None:
        return
    session.gen += 1
    _stop_feeding(session)
    try:
        session.proc.terminate(force=True)
    except Exception:
        pass
    for done in session.on_close:
        try:
            done()
        except Exception:
            continue
    events.publish("terminal.closed", id=sid)


def get(sid: str) -> Session:
    session = SESSIONS.get(sid)
    if session is None:
        raise KeyError(sid)
    return session


def close_all() -> None:
    for sid in list(SESSIONS):
        close(sid)
