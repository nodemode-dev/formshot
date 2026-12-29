# Autumn leaves, 80 cm across: beech, maple and oak lying three deep, yellow through rust to brown, wet and curling
red = 0.35         # share of red leaves
def fall(n, size, seed):
    return scatter(count=n, shape="leaf", size=size, scale=(0.6, 1), aspect=0.55, angle_spread=360, evenness=0.4, value=(0.3, 1), profile="dome", softness=0.6, rough=0.6, seed=seed)
def paint(l, seed):
    r, s = tile_random(l.id, seed=seed).value, tile_random(l.id, seed=seed + 1).value
    body = ramp((r + 0.6 * (red - 0.35)).clamp(), [(0, "#8a6a2c"), (0.25, "#c79a35"), (0.45, "#b56b28"), (0.65, "#8c4321"), (0.82, "#7a2a1c"), (1, "#5c3a26")])
    rib  = (0.05 - abs(l.uv.y)).smoothstep(0, 0.05)
    side = (0.5 + 0.5 * sin((l.uv.x * 4 + abs(l.uv.y) * 2.2) * 6.2832)).smoothstep(0.8, 1) * 0.5
    return mix(body * (0.7 + 0.5 * s), "#d9b878", max(rib, side) * 0.45)
a, b, c = fall(110, 0.1, 1), fall(120, 0.1, 2), fall(130, 0.09, 3)
d    = fine_detail(size=0.02, specks=0.45, pits=0.25, seed=4)
soil = mix("#1f1610", "#3b2b1d", d.tint)
lift = 0.12 * fbm(freq=12, octaves=5, gain=0.6, seed=5)
material(relief=0.03, tile_size=0.8, base=surface(albedo=soil, roughness=0.9, height=0.1 * d.height), layers=[
    layer("lowest", surface(albedo=paint(c, 11) * 0.65 * (0.6 + 0.8 * d.tone), roughness=0.7, height=0.2 + 0.2 * c.height + lift), mask=c.height.smoothstep(0.02, 0.05), height=replace(level=0, scale=1)),
    layer("middle", surface(albedo=paint(b, 21) * 0.85 * (0.6 + 0.8 * d.tone), roughness=0.6, height=0.42 + 0.22 * b.height + lift), mask=b.height.smoothstep(0.02, 0.05), height=replace(level=0, scale=1)),
    layer("top", surface(albedo=paint(a, 31) * (0.6 + 0.8 * d.tone), roughness=0.5, height=0.64 + 0.24 * a.height + lift), mask=a.height.smoothstep(0.02, 0.05), height=replace(level=0, scale=1)),
])
