"""Dress parts with library materials chosen from their names, as one undo step.

./formshot script python/examples/dress_by_part_name.py [--rules rules.json] [--dry-run]

A rule maps a word found in a part's name to library search words or a preset id, for example
{"gold": "gold satin", "lens": "glass/clear", "body": "anodised aluminium"}.
Each part takes the rule of the longest word its name contains; parts no rule reaches keep their material.
"""

import argparse
import json
import re
from pathlib import Path

import formshot

RULES = {
    "gold": "gold",
    "silver": "silver",
    "chrome": "chrome",
    "steel": "steel",
    "aluminium": "aluminium",
    "aluminum": "aluminium",
    "copper": "copper",
    "brass": "brass",
    "bronze": "bronze",
    "titanium": "titanium",
    "metal": "metal brushed",
    "glass": "glass clear",
    "lens": "glass clear",
    "plastic": "plastic glossy",
    "rubber": "rubber",
    "tyre": "rubber",
    "tire": "rubber",
    "wood": "wood",
    "ceramic": "ceramic",
    "fabric": "fabric",
    "leather": "leather",
    "paint": "paint",
    "water": "water",
}


def parts(nodes: list) -> list[dict]:
    found = []
    for node in nodes:
        if node.get("kind") == "part":
            found.append(node)
        found += parts(node.get("children") or [])
    return found


def preset(fs, wanted: str, cache: dict) -> str | None:
    if wanted not in cache:
        cache[wanted] = None
        if "/" in wanted:
            try:
                fs.library.get(id=wanted)
                cache[wanted] = wanted
            except formshot.CommandError:
                pass
        if cache[wanted] is None:
            hits = fs.library.list(query=wanted, limit=1).get("presets") or []
            cache[wanted] = hits[0]["id"] if hits else None
    return cache[wanted]


def main() -> None:
    parser = argparse.ArgumentParser(description="Dress parts with library materials chosen from their names.")
    parser.add_argument("--rules", type=Path, help="a JSON object of name word to search words or preset id")
    parser.add_argument("--dry-run", action="store_true", help="show the plan without changing the document")
    options = parser.parse_args()
    rules = RULES
    if options.rules:
        rules = {str(k).lower(): str(v) for k, v in json.loads(options.rules.read_text(encoding="utf-8")).items()}
    words = sorted(rules, key=len, reverse=True)

    fs = formshot.connect(name="dress by part name")
    cache: dict = {}
    plan: dict[str, list[str]] = {}
    for part in parts(fs.scene.summary()["nodes"]):
        name = str(part.get("name") or "").lower()
        word = next((w for w in words if re.search(rf"(?<![a-z]){re.escape(w)}", name)), None)
        if word is None:
            continue
        chosen = preset(fs, rules[word], cache)
        if chosen is None:
            print(f"{part['name']}: no library preset for {rules[word]!r}")
            continue
        print(f"{part['name']}: {chosen} (from {word!r})")
        plan.setdefault(chosen, []).append(part["id"])
    if not plan:
        print("No part name matched a rule; nothing changed.")
        return
    if options.dry_run:
        print("Dry run: nothing changed.")
        return
    with fs.batch("Dress by part name") as batch:
        for chosen, ids in plan.items():
            batch.library.apply(id=chosen, nodes=ids)
    print(f"Applied {len(plan)} preset(s) to {sum(len(v) for v in plan.values())} part(s) as one undo step.")


if __name__ == "__main__":
    main()
