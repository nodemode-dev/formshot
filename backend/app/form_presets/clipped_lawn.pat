# A clipped lawn, 1 m across: dense blades from fresh to straw, clover leaves here and there, dark soil deep between
dry  = 0.25        # straw among the green
ground = fbm(freq=6, octaves=6, gain=0.6, seed=1)
a    = plants(habit="grass", count=1400, size=0.045, leaf=0.003, fullness=1, upright=0.15, dead=dry, seed=2)
b    = plants(habit="grass", count=1600, size=0.045, leaf=0.003, fullness=1, upright=0.2, dead=dry * 0.7, seed=3)
r, s = tile_random(a.id, seed=4).value, tile_random(b.id, seed=5).value
soil = mix("#2a2118", "#4c3d2c", ground)
g1   = mix(ramp(0.6 * s + 0.4 * ground, [(0, "#2f4d1c"), (0.5, "#47702a"), (1, "#6d9339")]), "#a8985a", b.dry)
g2   = mix(ramp(0.6 * r + 0.4 * ground, [(0, "#3f6a24"), (0.5, "#5f8f35"), (1, "#8fb552")]), "#c2b06e", a.dry)
low  = mix("#26371a", "#3d5727", fbm(freq=100, octaves=4, gain=0.85, seed=6))
bed  = mix(soil, low, 0.8)
material(relief=0.018, tile_size=1.0, base=surface(albedo=bed, roughness=0.92, height=0.2 * ground), layers=[
    layer("lower blades", surface(albedo=g1 * (0.65 + 0.5 * b.tip), roughness=0.62, height=0.3 + 0.35 * b.height), mask=b.leaf, height=replace(level=0, scale=1), small=True),
    layer("upper blades", surface(albedo=g2 * (0.7 + 0.45 * a.tip), roughness=0.55, height=0.55 + 0.4 * a.height), mask=a.leaf, height=replace(level=0, scale=1), small=True),
])
