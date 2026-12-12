"""Interface text for translation.

  extract   collect the English interface strings into frontend/src/i18n/strings.json
  check     check every string list against its language tables: missing and extra keys, {placeholder} mismatches

English is the source and the key: every table frontend/src/i18n/locales/<code>.json (with
frontend/src/i18n/modules/<module>/<code>.json merged over it) maps an English string to its translation.
Each list is checked against its own tables: strings.json against locales/, and each
modules/<module>/strings.json against the tables beside it.
Regional variants (es-MX, fr-CA) keep only the words that differ from their parent.
"""

import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SRC = ROOT / "frontend" / "src"
OUT = SRC / "i18n"
REGISTRY = ROOT / "native" / "crates" / "fsh-commands" / "src"
LANGS = ["es", "es-MX", "pt-BR", "fr", "fr-CA", "de", "it", "nl", "da", "fi", "nb", "sv", "ru", "pl", "cs", "hu", "uk", "tr",
         "zh-CN", "zh-TW", "ja", "ko", "id", "th", "vi"]
REGIONAL = {"es-MX", "fr-CA"}

CALLS = [
    re.compile(r"\bel\(\s*'[a-z0-9]+'\s*,\s*'[^']*'\s*,\s*'((?:[^'\\]|\\.)+)'"),
    re.compile(r"\bt\(\s*'((?:[^'\\]|\\.)+)'"),
    re.compile(r"\bfield\(\s*'((?:[^'\\]|\\.)+)'"),
    re.compile(r"\bchoices\(\s*'((?:[^'\\]|\\.)+)'"),
    re.compile(r"\bnote\(\s*'((?:[^'\\]|\\.)+)'"),
    re.compile(r"\[\s*'[a-z0-9_.-]+'\s*,\s*'((?:[^'\\]|\\.)+)'"),
    re.compile(r"\b(?:label|title|description)\s*:\s*'((?:[^'\\]|\\.)+)'"),
    re.compile(r"'(aria-label|placeholder|title)'\s*,\s*'((?:[^'\\]|\\.)+)'"),
    re.compile(r"\b(?:aria-label|title|placeholder)=\"([^\"$<>{}]+)\""),
    re.compile(r">([A-Z][^<>{}$`]{1,200})<"),
    re.compile(r"\b[cn]\(\s*'[a-z0-9_.]+'\s*,\s*'((?:[^'\\]|\\.)+)'"),
    re.compile(r"\bdef\(\s*'((?:[^'\\]|\\.)+)'"),
]
RUST_LABEL = re.compile(r'^\s*label:\s*"([^"]+)"', re.M)


def say(text: str) -> None:
    print(f"[formshot] {text}")


def looks_like_text(s: str) -> bool:
    if not re.search(r"[A-Za-z]", s) or len(s) > 300:
        return False
    if re.fullmatch(r"[a-z0-9_.:/#-]+", s):
        return False
    if s.startswith(("http", "/", "--", ".", "#")) or "=>" in s:
        return False
    return True


def extract() -> int:
    if not SRC.is_dir():
        say("frontend/src is not there yet; no interface strings to collect")
        return 1
    found: set[str] = set()
    for f in sorted(SRC.rglob("*.ts")):
        if "i18n" in f.parts or "pkg" in f.parts:
            continue
        text = f.read_text(encoding="utf-8")
        for rx in CALLS:
            for m in rx.finditer(text):
                s = m.group(m.lastindex or 1).replace("\\'", "'")
                if looks_like_text(s):
                    found.add(s.strip())
    for f in sorted(REGISTRY.glob("*.rs")):
        for m in RUST_LABEL.finditer(f.read_text(encoding="utf-8")):
            found.add(m.group(1))
    found.discard("")
    OUT.mkdir(parents=True, exist_ok=True)
    strings = sorted(found, key=lambda s: (s.lower(), s))
    (OUT / "strings.json").write_text(json.dumps(strings, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
    say(f"{len(strings)} interface strings in frontend/src/i18n/strings.json")
    return 0


def read_json(path: Path, kind: type):
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, UnicodeDecodeError, ValueError) as exc:
        return None, f"cannot be read ({exc})"
    if kind is list and not (isinstance(data, list) and all(isinstance(s, str) for s in data)):
        return None, "is not a list of strings"
    if kind is dict and not (isinstance(data, dict) and all(isinstance(v, str) for v in data.values())):
        return None, "is not an object of strings"
    return data, ""


def lists() -> list[tuple[str, Path, Path]]:
    found = [("app", OUT / "strings.json", OUT / "locales")]
    mods = OUT / "modules"
    for folder in sorted(d for d in mods.iterdir() if d.is_dir()) if mods.is_dir() else []:
        if any(folder.glob("*.json")):
            found.append((folder.name, folder / "strings.json", folder))
    return found


def check_list(name: str, source: Path, tables: Path) -> tuple[int, int]:
    rel = source.relative_to(ROOT).as_posix()
    if not source.is_file():
        print(f"  {name}: {rel} is not there, so its tables cannot be checked")
        return 0, 1
    strings, why = read_json(source, list)
    if strings is None:
        print(f"  {name}: {rel} {why}")
        return 0, 1
    keys = set(strings)
    gaps = 0
    for path in sorted(tables.glob("*.json")):
        if path.stem != "strings" and path.stem not in LANGS:
            print(f"  {name}: {path.name} is not a language the app loads (one of {', '.join(LANGS)})")
            gaps += 1
    for code in LANGS:
        path = tables / f"{code}.json"
        if not path.is_file():
            if code not in REGIONAL:
                print(f"  {name} {code}: no table {path.relative_to(ROOT).as_posix()}, {len(keys)} missing")
                gaps += 1
            continue
        table, why = read_json(path, dict)
        if table is None:
            print(f"  {name} {code}: {path.name} {why}")
            gaps += 1
            continue
        missing = [] if code in REGIONAL else [s for s in strings if s not in table]
        extra = [k for k in table if k not in keys]
        shifted = [en for en, tr in table.items() if sorted(re.findall(r"\{\w+\}", en)) != sorted(re.findall(r"\{\w+\}", tr))]
        if missing or extra:
            print(f"  {name} {code}: {len(missing)} missing, {len(extra)} extra")
        for s in missing[:5]:
            print(f"      missing {s!r}")
        for s in extra[:5]:
            print(f"      extra {s!r}")
        for s in shifted:
            print(f"  {name} {code}: placeholders differ in {s!r}")
        gaps += bool(missing) + bool(extra) + len(shifted)
    return len(keys), gaps


def check() -> int:
    if not (OUT / "strings.json").is_file():
        say("frontend/src/i18n/strings.json is not there yet; run ./formshot i18n extract")
        return 1
    found = lists()
    total = bad = 0
    for name, source, tables in found:
        count, gaps = check_list(name, source, tables)
        total += count
        bad += gaps
    if bad:
        say(f"{bad} gap(s) across {len(found)} string lists; each table must hold exactly the keys of its strings.json")
        return 1
    say(f"{len(found)} string lists ({total} strings) complete in all {len(LANGS) - len(REGIONAL)} languages; "
        f"{', '.join(sorted(REGIONAL))} hold only their differences")
    return 0


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    if cmd not in ("extract", "check"):
        print("usage: ./formshot i18n extract|check")
        sys.exit(2)
    sys.exit(extract() if cmd == "extract" else check())
