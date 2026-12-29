# Gold, 1.2 m across: plates overlapping like brickwork, rivets in close double rows
scuffs = 0.4    # scuffs and scratches
dirt = 0.3         # grime in the hollows and finger marks
t    = tiles(count=(2, 5), row_offset=0.5, gap=0.0022, bevel=0.0012, height_var=0.3, align="edge", seed=121)
v    = points([(0.5, 0.1), (0.0, 0.24)], repeat=(24, 5), size=0.006, profile="dome", seed=122).height
r    = tile_random(t.id, seed=123).value
a    = fbm(freq=7, octaves=8, gain=0.68, seed=124)
b    = scratches(count=500, length=(0.02, 0.2), width=0.0009, angle_spread=180, curve=0.2, seed=125)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#dcae58", "#f3d694", (0.35 * r + 0.45 * a + 0.3 * b * scuffs).clamp())
col  = mix(col, "#c09a5a", mark * 0.5)
material(relief=0.005, tile_size=1.2, base=surface(albedo=col, metallic=1, roughness=(0.3 + 0.18 * a + 0.12 * r + 0.1 * b * scuffs + 0.15 * mark).clamp(), height=0.55 * t.height + 0.03 * r + 0.4 * v - 0.05 * scuffs * b))
