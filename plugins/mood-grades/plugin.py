from formshot.plugin import Plugin

p = Plugin()

NEUTRAL = {
    "exposure": 0.0, "contrast": 1.0, "saturation": 1.0, "temperature": 6000.0, "tint": 0.0,
    "shadows": 0.0, "highlights": 0.0, "blacks": 0.0, "whites": 0.0,
    "bloom": 0.0, "vignette": 0.0, "sharpen": 0.0,
}
GRADES = {
    "warm-studio": ("Warm studio", {"exposure": 0.2, "temperature": 6800, "saturation": 1.08, "contrast": 1.05, "highlights": -0.15}),
    "cool-steel": ("Cool steel", {"temperature": 5200, "contrast": 1.12, "saturation": 0.9, "shadows": 0.1}),
    "catalogue-clean": ("Catalogue clean", {"exposure": 0.3, "contrast": 1.05, "whites": 0.15, "shadows": 0.2, "sharpen": 0.4}),
    "moody-dark": ("Moody dark", {"exposure": -0.5, "contrast": 1.2, "saturation": 0.9, "highlights": -0.2, "blacks": -0.1, "vignette": 0.35}),
    "soft-glow": ("Soft glow", {"exposure": 0.1, "contrast": 0.92, "saturation": 1.05, "highlights": -0.2, "bloom": 0.25}),
    "monochrome": ("Monochrome", {"saturation": 0.0, "contrast": 1.15, "vignette": 0.2}),
    "punchy": ("Punchy", {"saturation": 1.3, "contrast": 1.2, "sharpen": 0.6}),
}
BY_NAME = {name: values for name, values in GRADES.values()}
strength = {"value": 1.0}


def apply_grade(values, mix=1.0):
    mixed = {k: NEUTRAL[k] + (values.get(k, NEUTRAL[k]) - NEUTRAL[k]) * mix for k in NEUTRAL}
    p.client.call("image.set", mixed)


def make_command(values):
    return lambda ctx: apply_grade(values, strength["value"])


for slug, (name, values) in GRADES.items():
    p.command(slug)(make_command(values))


@p.command("reset")
def reset(ctx):
    apply_grade({})


@p.panel("mood-grades")
def panel(change):
    field = change.get("field")
    if field == "reset":
        apply_grade({})
        return
    all_values = change.get("values", {})
    strength["value"] = max(0.0, min(1.0, float(all_values.get("strength", strength["value"]))))
    grade = all_values.get("grade")
    if field in ("grade", "strength") and grade in BY_NAME:
        apply_grade(BY_NAME[grade], strength["value"])


p.run()
