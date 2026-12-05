from formshot.plugin import Plugin

p = Plugin()
values = {"loud": False, "mode": "parts"}


def describe():
    summary = p.client.call("scene.summary", {})
    parts = [n for n in summary["nodes"] if n["kind"] == "part"]
    if values["mode"] == "selected":
        return f"{len(summary['selection'])} selected"
    return f"{len(parts)} parts"


@p.command("count")
def count(ctx):
    text = describe()
    p.log(text)
    p.toast(text)


@p.panel("template")
def panel(change):
    values.update(change.get("values", {}))
    if change.get("field") == "go":
        p.set_panel("template", {"status": describe()})


@p.on("selection")
def selection(event):
    if values["loud"]:
        p.toast(describe())


p.run()
