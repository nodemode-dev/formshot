# Heather moor, 1 m across: low mounds of purple heather and dark stems
dead  = 0.3        # dry blades
g    = fbm(freq=5, octaves=6, gain=0.6, seed=22)
a    = plants(habit="grass", count=2200, size=0.03, leaf=0.003, fullness=1, upright=0.5, dead=dead, seed=23)
b    = plants(habit="grass", count=2000, size=0.032, leaf=0.003, fullness=1, upright=0.2, dead=dead, seed=24)
r, s = tile_random(a.id, seed=25).value, tile_random(b.id, seed=26).value
top  = mix(ramp(r, [(0.0, "#5a3f55"), (0.33, "#74526d"), (0.67, "#46422c"), (1.0, "#8f6c86")]), "#b8a566", a.dry * 0.7)
low  = mix(ramp(s, [(0.0, "#5a3f55"), (0.33, "#74526d"), (0.67, "#46422c"), (1.0, "#8f6c86")]) * 0.7, "#8d7d49", b.dry * 0.7)
fl   = scatter(count=1500, size=0.007, scale=(0.4, 1), seed=27)
material(relief=0.02, tile_size=1, base=surface(albedo="#46422c" * (0.5 + 0.5 * g), roughness=0.92, height=0.5 * worley(scale=6, bend=0.7, seed=81).f1.clamp()), layers=[
    layer("lower blades", surface(albedo=low * (0.7 + 0.5 * b.tip), roughness=0.65, height=0.3 + 0.35 * b.height), mask=b.leaf, height=replace(level=0, scale=1), small=True),
    layer("upper blades", surface(albedo=top * (0.75 + 0.45 * a.tip), roughness=0.58, height=0.55 + 0.4 * a.height), mask=a.leaf, height=replace(level=0, scale=1), small=True),
    layer("flowers", surface(albedo="#a86aa0", roughness=0.7, height=0.6), mask=fl.height.smoothstep(0.1, 0.3), height=replace(level=0, scale=1), small=True),
])
