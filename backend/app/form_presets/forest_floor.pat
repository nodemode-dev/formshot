# Forest floor, 1 m across: black humus, twigs, broken leaves, needles and spots of moss
moss = 0.35        # moss patches
soft = fbm(freq=4, octaves=6, gain=0.6, seed=1)
tw   = debris(size=0.18, smallest=0.02, wide=0.06, amount=0.22, small=0.4, split=0.1, chips=0.3, bend=0.5, torn=0.6, seed=2)
lv   = scatter(count=130, shape="leaf", size=0.05, scale=(0.4, 1), aspect=0.55, angle_spread=360, value=(0.3, 1), profile="dome", softness=0.6, rough=0.8, seed=3)
r, s = tile_random(tw.id, seed=4).value, tile_random(lv.id, seed=5).value
d    = fine_detail(size=0.03, specks=0.5, pits=0.4, seed=6)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=7)
grow = (fbm(freq=5, octaves=8, gain=0.68, seed=8) - 0.66 + 0.4 * moss).smoothstep(0, 0.06)
soil = palette(colors=[(0, "#2b2018"), (0.5, "#3d2e21"), (0.8, "#4f3c2a"), (1, "#1f1711")], size=0.06, speckle=0.5, seed=9) * (0.5 + d.tone)
leaf = ramp(s, [(0, "#6b4527"), (0.4, "#8f6236"), (0.7, "#a9814d"), (1, "#533521")]) * (0.6 + 0.7 * d.tone)
leaf = mix(leaf, "#c4a06d", (0.05 - abs(lv.uv.y)).smoothstep(0, 0.05) * 0.5)
twig = mix("#4a3a2c", "#8d7a64", 0.5 * r + 0.5 * tw.grain) * (0.6 + 0.6 * tw.grain)
material(relief=0.035, tile_size=1.0, base=surface(albedo=soil, roughness=0.95, height=0.3 * soft + 0.08 * d.height), layers=[
    layer("moss", surface(albedo=mix("#33401a", "#7f9440", fuzz), roughness=0.95, height=0.3 * soft + 0.22 + 0.14 * fuzz), mask=grow, height=replace(level=0, scale=1)),
    layer("leaves", surface(albedo=leaf, roughness=0.78, height=0.3 * soft + 0.24 + 0.16 * lv.height), mask=lv.height.smoothstep(0.03, 0.08), height=replace(level=0, scale=1)),
    layer("twigs", surface(albedo=twig, roughness=0.85, height=0.34 * soft + 0.2 + 0.45 * tw.height), mask=tw.cover, height=replace(level=0, scale=1), small=True),
])
