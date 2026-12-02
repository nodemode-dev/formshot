import re
import sys
from pathlib import Path

LOCK = Path(__file__).resolve().parent.parent / "native" / "Cargo.lock"

if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("usage: python setup/locked_version.py CRATE", file=sys.stderr)
        sys.exit(2)
    text = LOCK.read_text(encoding="utf-8") if LOCK.is_file() else ""
    found = re.search(rf'^name = "{re.escape(sys.argv[1])}"\r?\nversion = "([^"]+)"', text, re.M)
    print(found.group(1) if found else "")
