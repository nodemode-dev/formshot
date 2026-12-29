# Dry meadow, 1 m across: long straw-yellow blades lying over each other
dead  = 0.3        # dry blades
g    = fbm(freq=5, octaves=6, gain=0.6, seed=21)
a    = plants(habit="grass", count=700, size=0.11, leaf=0.003, fullness=1, upright=0.02, dead=dead, seed=22)
b    = plants(habit="grass", count=800, size=0.1, leaf=0.003, fullness=1, upright=0.2, dead=dead, seed=23)
r, s = tile_random(a.id, seed=24).value, tile_random(b.id, seed=25).value
top  = mix(ramp(r, [(0.0, "#8f7f45"), (0.33, "#a8975a"), (0.67, "#756733"), (1.0, "#c2b377")]), "#b8a566", a.dry * 0.7)
low  = mix(ramp(s, [(0.0, "#8f7f45"), (0.33, "#a8975a"), (0.67, "#756733"), (1.0, "#c2b377")]) * 0.7, "#8d7d49", b.dry * 0.7)
fl   = scatter(count=40, size=0.005, scale=(0.5, 1), seed=26)
material(relief=0.02, tile_size=1, base=surface(albedo="#756733" * (0.5 + 0.5 * g), roughness=0.92, height=0.2 * g), layers=[
    layer("lower blades", surface(albedo=low * (0.7 + 0.5 * b.tip), roughness=0.65, height=0.3 + 0.35 * b.height), mask=b.leaf, height=replace(level=0, scale=1), small=True),
    layer("upper blades", surface(albedo=top * (0.75 + 0.45 * a.tip), roughness=0.58, height=0.55 + 0.4 * a.height), mask=a.leaf, height=replace(level=0, scale=1), small=True),
    layer("flowers", surface(albedo="#efe3a0", roughness=0.7, height=0.6), mask=fl.height.smoothstep(0.1, 0.3), height=replace(level=0, scale=1), small=True),
])
