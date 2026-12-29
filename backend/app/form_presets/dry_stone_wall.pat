# Dry stone wall, 1.8 m across: flat-bedded grey stones stacked without mortar, chinks filled with slivers, moss on the ledges
moss = 0.35        # moss on the ledges
t    = ashlar(count=(4, 13), course_var=0.8, length_var=0.8, row_offset=0.4, gap=0.004, bevel=0.008, height_var=0.4, size_var=0.08, corner=0.005, wear=0.7, seed=1)
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
split = warp(aniso_noise(scale=(14, 44), octaves=5, gain=0.62, seed=7), amount=0.03, freq=8, octaves=3, seed=8)
lump = fbm(freq=22, octaves=5, gain=0.6, mode="ridged", seed=9)
d    = fine_detail(id=t.id, size=0.04, specks=0.45, pits=0.35, seed=4)
soft = fbm(freq=6, octaves=8, gain=0.67, seed=5)
h    = t.height.smoothstep(0.02, 0.6) * (0.35 + 0.3 * q + 0.22 * split + 0.18 * lump)
deep = t.height.smoothstep(0.2, 0.03)
stone = palette(id=t.id, colors=[(0, "#77756f"), (0.35, "#93908a"), (0.6, "#6a665f"), (0.8, "#a39a89"), (1, "#7f7163")], size=0.12, seed=6) * (0.42 + 0.7 * d.tone + 0.3 * split) * (0.9 + 0.15 * r)
grow = (soft - 0.7 + 0.4 * moss).smoothstep(0, 0.1) * t.height.smoothstep(0.3, 0.55)
material(relief=0.07, tile_size=1.8, base=surface(albedo=mix(mix(stone, mix("#4d5a24", "#8b9a4c", d.tone), grow * 0.8), "#1a1714", deep), roughness=0.92, height=h + 0.03 * d.height + 0.03 * grow))
