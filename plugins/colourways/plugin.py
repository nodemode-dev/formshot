from formshot.plugin import Plugin

p = Plugin()

SETS = {
    "Nordic": ["paint/matte-white", "paint/matte-sage", "wood/oak-oiled", "paint/satin-grey"],
    "Primaries": ["paint/gloss-red", "paint/gloss-blue", "paint/gloss-yellow", "paint/gloss-white"],
    "Anodised": ["metal/aluminium-anodised-blue", "metal/aluminium-anodised-red", "metal/aluminium-anodised-gold", "metal/aluminium-anodised-black"],
    "Earth": ["paint/matte-terracotta", "wood/walnut-oiled", "stone/sandstone", "fabric/linen-natural"],
    "Studio neutrals": ["paint/satin-white", "paint/satin-grey", "paint/matte-black", "metal/aluminium-satin"],
}
NAMES = list(SETS)
current = {"index": -1}


def apply_set(index):
    ids = p.client.call("scene.summary", {})["selection"]
    if not ids:
        p.toast("Select one or more parts first")
        return
    current["index"] = index % len(NAMES)
    name = NAMES[current["index"]]
    presets = SETS[name]
    commands = [
        {"name": "library.apply", "args": {"id": presets[i % len(presets)], "nodes": [node]}}
        for i, node in enumerate(ids)
    ]
    p.client.batch("Colourway: " + name, commands)
    p.set_panel("colourways", {"colourway": name, "status": f"{name} on {len(ids)} selected"})


@p.command("next")
def next_set(ctx):
    apply_set(current["index"] + 1)


@p.command("previous")
def previous_set(ctx):
    apply_set(current["index"] - 1)


@p.panel("colourways")
def panel(change):
    field = change.get("field")
    if field == "next":
        apply_set(current["index"] + 1)
    elif field == "previous":
        apply_set(current["index"] - 1)
    elif field == "colourway" and change.get("value") in SETS:
        apply_set(NAMES.index(change["value"]))


p.run()
