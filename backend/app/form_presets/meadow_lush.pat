# Lush meadow, 1 m across: thick green blades
dead  = 0.3        # dry blades
g    = fbm(freq=5, octaves=6, gain=0.6, seed=1)
a    = plants(habit="grass", count=1200, size=0.06, leaf=0.003, fullness=1, upright=0.15, dead=dead, seed=2)
b    = plants(habit="grass", count=1400, size=0.055, leaf=0.003, fullness=1, upright=0.2, dead=dead, seed=3)
r, s = tile_random(a.id, seed=4).value, tile_random(b.id, seed=5).value
top  = mix(ramp(r, [(0.0, "#3d6a26"), (0.33, "#4f8030"), (0.67, "#2e531c"), (1.0, "#6b9c45")]), "#b8a566", a.dry * 0.7)
low  = mix(ramp(s, [(0.0, "#3d6a26"), (0.33, "#4f8030"), (0.67, "#2e531c"), (1.0, "#6b9c45")]) * 0.7, "#8d7d49", b.dry * 0.7)
fl   = scatter(count=40, size=0.005, scale=(0.5, 1), seed=6)
material(relief=0.02, tile_size=1, base=surface(albedo="#2e531c" * (0.5 + 0.5 * g), roughness=0.92, height=0.2 * g), layers=[
    layer("lower blades", surface(albedo=low * (0.7 + 0.5 * b.tip), roughness=0.65, height=0.3 + 0.35 * b.height), mask=b.leaf, height=replace(level=0, scale=1), small=True),
    layer("upper blades", surface(albedo=top * (0.75 + 0.45 * a.tip), roughness=0.58, height=0.55 + 0.4 * a.height), mask=a.leaf, height=replace(level=0, scale=1), small=True),
    layer("flowers", surface(albedo="#efe3a0", roughness=0.7, height=0.6), mask=fl.height.smoothstep(0.1, 0.3), height=replace(level=0, scale=1), small=True),
])
