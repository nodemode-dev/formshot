# Granite setts, 1.6 m across: hand-split cubes in wandering rows, crowns polished by wheels, sand and thin moss between
moss = 0.4         # moss in the joints
t    = tiles(count=(11, 11), row_offset=0.5, gap=0.005, bevel=0.016, height_var=0.3, row_jitter=0.3, size_var=0.12, corner=0.009, wear=0.6, seed=1)
r, s = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.6, pits=0.3, seed=4)
lump = fbm(freq=26, octaves=5, gain=0.6, seed=5)
face = t.height.smoothstep(0.08, 0.35)
stone = ramp(r, [(0, "#6f6f70"), (0.3, "#8b8a88"), (0.55, "#a19b93"), (0.75, "#83766d"), (0.9, "#5b5d61")], interpolation="constant") * (0.5 + d.tone)
walk = fbm(freq=3, octaves=6, gain=0.6, seed=6).smoothstep(0.35, 0.65) * t.height.smoothstep(0.7, 1)
grow = (fbm(freq=7, octaves=7, gain=0.68, seed=7) - 0.7 + 0.45 * moss).smoothstep(0, 0.12)
sand = mix(mix("#6d6252", "#98896f", d.tint), mix("#4b5a27", "#7f8f41", d.tone), grow)
material(relief=0.03, tile_size=1.6, base=surface(albedo=mix(sand, stone, face), roughness=mix(0.94, 0.72 - 0.26 * walk, face), height=mix(0.22 + 0.1 * grow, 0.72 * t.height + 0.16 * lump + 0.1 * s, face) + 0.04 * d.height))
