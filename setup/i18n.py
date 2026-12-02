"""Interface text for translation.

  extract   collect the English interface strings into frontend/src/i18n/strings.json
  check     report each language table's coverage of strings.json and any {placeholder} mismatch

English is the source and the key: every table frontend/src/i18n/locales/<code>.json (with
frontend/src/i18n/modules/<module>/<code>.json merged over it) maps an English string to its translation.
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


def check() -> int:
    source = OUT / "strings.json"
    if not source.is_file():
        say("frontend/src/i18n/strings.json is not there yet; run ./formshot i18n extract")
        return 1
    strings = json.loads(source.read_text(encoding="utf-8"))
    bad = 0
    for code in LANGS:
        table: dict[str, str] = {}
        for path in [OUT / "locales" / f"{code}.json", *sorted((OUT / "modules").glob(f"*/{code}.json"))]:
            if path.is_file():
                table.update(json.loads(path.read_text(encoding="utf-8")))
        have = sum(1 for s in strings if s in table)
        for en, tr in table.items():
            if sorted(re.findall(r"\{\w+\}", en)) != sorted(re.findall(r"\{\w+\}", tr)):
                print(f"  {code}: placeholders differ in {en!r}")
                bad += 1
        if code in REGIONAL:
            print(f"  {code:6} regional overrides ({len(table)})")
            continue
        print(f"  {code:6} {have}/{len(strings)} ({100 * have // max(1, len(strings))}%)")
        for s in [s for s in strings if s not in table][:5]:
            print(f"         missing {s!r}")
        if have < len(strings):
            bad += 1
    return 1 if bad else 0


if __name__ == "__main__":
    cmd = sys.argv[1] if len(sys.argv) > 1 else "check"
    if cmd not in ("extract", "check"):
        print("usage: ./formshot i18n extract|check")
        sys.exit(2)
    sys.exit(extract() if cmd == "extract" else check())
