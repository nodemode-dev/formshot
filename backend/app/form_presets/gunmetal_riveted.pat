# Gunmetal, 1.2 m across: riveted panels with scuffs
scuffs = 0.4    # scuffs and scratches
dirt = 0.3         # grime in the hollows and finger marks
t    = tiles(count=(3, 3), row_offset=0, gap=0.0022, bevel=0.0012, height_var=0.3, align="edge", seed=1)
v    = points([(0.04, 0.04), (0.2, 0.04), (0.35, 0.04), (0.5, 0.04), (0.65, 0.04), (0.8, 0.04), (0.96, 0.04), (0.04, 0.96), (0.2, 0.96), (0.35, 0.96), (0.5, 0.96), (0.65, 0.96), (0.8, 0.96), (0.96, 0.96), (0.04, 0.2), (0.04, 0.35), (0.04, 0.5), (0.04, 0.65), (0.04, 0.8), (0.96, 0.2), (0.96, 0.35), (0.96, 0.5), (0.96, 0.65), (0.96, 0.8)], repeat=(3, 3), size=0.0055, profile="dome", seed=2).height
r    = tile_random(t.id, seed=3).value
a    = fbm(freq=7, octaves=8, gain=0.68, seed=4)
b    = scratches(count=500, length=(0.02, 0.2), width=0.0009, angle_spread=180, curve=0.2, seed=5)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#878a90", "#a2a6ac", (0.35 * r + 0.45 * a + 0.3 * b * scuffs).clamp())
col  = mix(col, "#86827d", mark * 0.5)
material(relief=0.005, tile_size=1.2, base=surface(albedo=col, metallic=1, roughness=(0.3 + 0.18 * a + 0.12 * r + 0.1 * b * scuffs + 0.15 * mark).clamp(), height=0.55 * t.height + 0.03 * r + 0.4 * v - 0.05 * scuffs * b))
