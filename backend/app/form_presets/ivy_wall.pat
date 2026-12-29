# Ivy over a dark wall, 1 m across: glossy lobed leaves with pale veins, all hanging the same way, young ones lighter
young = 0.3        # share of light young leaves
def leaves(n, size, seed):
    return scatter(count=n, shape="leaf", size=size, scale=(0.5, 1), aspect=0.75, angle=90, angle_spread=70, evenness=0.6, value=(0.3, 1), profile="dome", softness=0.5, rough=0.35, seed=seed)
def paint(l, seed):
    r = tile_random(l.id, seed=seed).value
    body = ramp((r + young - 0.3).clamp(), [(0, "#16301a"), (0.45, "#234a25"), (0.75, "#3b6b30"), (1, "#7f9f4c")])
    rib  = (0.045 - abs(l.uv.y)).smoothstep(0, 0.045)
    fan  = (0.5 + 0.5 * cos((abs(l.uv.y) * 1.6 - l.uv.x) * 9.5)).smoothstep(0.86, 1) * 0.8
    return mix(body, "#a9bd86", max(rib, fan) * 0.55)
a, b = leaves(190, 0.085, 1), leaves(260, 0.075, 2)
d    = fine_detail(size=0.03, specks=0.3, pits=0.2, seed=3)
wall = palette(colors=[(0, "#3a362f"), (0.5, "#4f493f"), (1, "#2b2822")], size=0.08, seed=4) * (0.5 + d.tone)
stem = scratches(count=60, length=(0.2, 0.5), width=0.006, angle=80, angle_spread=60, curve=0.6, profile="round", seed=5)
material(relief=0.05, tile_size=1.0, base=surface(albedo=mix(wall, "#5b4632", stem.smoothstep(0.2, 0.5)), roughness=0.92, height=0.08 * d.height + 0.12 * stem), layers=[
    layer("under leaves", surface(albedo=paint(b, 11) * (0.5 + 0.5 * d.tone), roughness=0.42, height=0.25 + 0.3 * b.height), mask=b.height.smoothstep(0.02, 0.05), height=replace(level=0, scale=1)),
    layer("top leaves", surface(albedo=paint(a, 21) * (0.8 + 0.4 * d.tone), roughness=0.3, height=0.55 + 0.4 * a.height), mask=a.height.smoothstep(0.02, 0.05), height=replace(level=0, scale=1)),
])
