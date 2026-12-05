#!/usr/bin/env python3
import os
import runpy
import subprocess
import sys
import tempfile
import time

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
PYTHON = os.path.join(ROOT, "python")
USAGE = """usage: ./formshot script [--service] FILE [args ...]
       ./formshot script [--service] -c CODE [args ...]
       ./formshot script [--service] - [args ...]      (the script on stdin)

Runs a Python script with FormShot's Python client (import formshot) against the running FormShot.
--service starts a FormShot service without a window when none answers, and leaves it running.
Relative paths are taken from the folder the command was run in."""


def say(text: str) -> None:
    print(f"[formshot] {text}", file=sys.stderr)


def answers(formshot) -> str | None:
    try:
        with formshot.connect(name="formshot script"):
            return None
    except formshot.FormShotError as error:
        return str(error)


def start_service(formshot) -> str | None:
    log = os.path.join(tempfile.gettempdir(), "formshot-service.log")
    launcher = os.path.join(ROOT, "formshot.bat" if os.name == "nt" else "formshot")
    say(f"starting a FormShot service without a window (./formshot serve --headless); its log: {log}")
    with open(log, "ab") as out:
        proc = subprocess.Popen([launcher, "serve", "--headless"], cwd=ROOT, stdin=subprocess.DEVNULL, stdout=out, stderr=out,
                                start_new_session=(os.name != "nt"), creationflags=(0x208 if os.name == "nt" else 0))
    last = "it did not write its discovery file"
    for _ in range(180):
        time.sleep(0.5)
        if proc.poll() is not None:
            return f"the service stopped (exit {proc.returncode}); see {log}"
        last = answers(formshot) or ""
        if not last:
            return None
    return f"the service did not answer within 90 s: {last}; see {log}"


def main(argv: list[str]) -> int:
    service = False
    while argv and argv[0] in ("--service", "-h", "--help"):
        if argv[0] != "--service":
            print(USAGE)
            return 0
        service = True
        argv = argv[1:]
    if not argv:
        print(USAGE, file=sys.stderr)
        return 2
    cwd = os.environ.get("FSH_CWD") or os.getcwd()
    os.chdir(cwd)
    here = os.path.dirname(os.path.abspath(__file__))
    sys.path[:] = [entry for entry in sys.path if os.path.abspath(entry or os.curdir) != here]
    sys.path.insert(0, PYTHON)
    import formshot
    problem = answers(formshot)
    if problem and service:
        problem = start_service(formshot)
    if problem:
        say(problem)
        if not service:
            say("start FormShot first, or add --service to start one without a window")
        return 1
    if argv[0] == "-c":
        if len(argv) < 2:
            print(USAGE, file=sys.stderr)
            return 2
        code, label, rest = argv[1], "<-c>", argv[2:]
        sys.path.insert(0, cwd)
    elif argv[0] == "-":
        code, label, rest = sys.stdin.read(), "<stdin>", argv[1:]
        sys.path.insert(0, cwd)
    else:
        path = os.path.abspath(argv[0])
        if not os.path.isfile(path):
            say(f"no such script: {path}")
            return 2
        code, label, rest = None, path, argv[1:]
        sys.path.insert(0, os.path.dirname(path))
    sys.argv = [label if code is None else argv[0], *rest]
    try:
        if code is None:
            runpy.run_path(label, run_name="__main__")
        else:
            exec(compile(code, label, "exec"), {"__name__": "__main__", "__builtins__": __builtins__})
    except formshot.FormShotError as error:
        say(f"error: {error}")
        return 1
    except KeyboardInterrupt:
        return 130
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
