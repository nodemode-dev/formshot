from formshot.plugin import Plugin

p = Plugin()

NAME = "Auto materials (plugin)"
WORDS = [
    ("metal/stainless-steel-satin", "stainless inox edelstahl rostfrei inoxydable ステンレス"),
    ("metal/brass-satin", "brass messing laiton latón laton 真鍮"),
    ("metal/copper-satin", "copper kupfer cuivre cobre 銅"),
    ("metal/gold-satin", "gold dorado doré 金色"),
    ("metal/titanium-satin", "titan チタン"),
    ("metal/chromium-polished", "chrom cromo クロム"),
    ("metal/aluminium-satin", "alumin アルミ"),
    ("metal/iron-satin", "steel stahl acier acero 鋼 スチール"),
    ("glass/window-glass-clear", "glass glas verre vidrio cristal ガラス"),
    ("rubber/silicone-rubber-white", "silicone silikon silicona シリコン"),
    ("rubber/black-rubber-satin", "rubber gummi caoutchouc goma ゴム"),
    ("wood/walnut-oiled", "walnut nussbaum noyer nogal"),
    ("wood/oak-oiled", "wood holz bois madera 木材"),
    ("ceramic/porcelain-glazed", "porcelain porzellan porcelaine porcelana 磁器"),
    ("ceramic/glazed-white", "ceramic keramik céramique ceramique cerámica ceramica セラミック"),
    ("stone/marble-white-polished", "marble marmor marbre mármol marmol 大理石"),
    ("stone/concrete", "concrete beton béton hormigón hormigon コンクリート"),
    ("plastic/abs-grey-matte", "plastic kunststoff plastique plástico plastico プラスチック 樹脂"),
    ("fabric/cotton-white", "cotton baumwolle coton algodón algodon 綿"),
]
settings = {"key": "source.node", "selected": True, "imports": False}


def build_rules():
    rules = []
    for preset, words in WORDS:
        for word in words.split():
            pattern = f"*{word}*"
            rules.append({"field": "part", "pattern": pattern, "preset": preset})
            rules.append({"field": "material", "pattern": pattern, "preset": preset})
            if settings["key"]:
                rules.append({"field": "metadata", "key": settings["key"], "pattern": pattern, "preset": preset})
    return rules


def scope():
    if not settings["selected"]:
        return {}
    ids = p.client.call("scene.summary", {})["selection"]
    return {"parts": ids} if ids else {}


def through_template(command):
    saved = p.client.call("template.save", {
        "name": NAME,
        "description": "Made by the Auto materials plugin and removed again after use.",
        "rules": build_rules(),
    })
    try:
        return p.client.call(command, {"id": saved["id"], **scope()})
    finally:
        p.client.call("template.remove", {"id": saved["id"]})


def run(command):
    result = through_template(command)
    text = f"{result['matched']} parts matched, {result['unmatched']} left alone"
    p.set_panel("auto-materials", {"status": text})
    p.toast(text)


@p.command("dress")
def dress(ctx):
    run("template.apply")


@p.command("preview")
def preview(ctx):
    run("template.preview")


@p.panel("auto-materials")
def panel(change):
    settings.update({k: v for k, v in change.get("values", {}).items() if k in settings})
    if change.get("field") in ("dress", "preview"):
        run("template." + ("apply" if change["field"] == "dress" else "preview"))


@p.on("imported")
def imported(event):
    if settings["imports"]:
        run("template.apply")


p.run()
