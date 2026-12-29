# Orange brick, 1.2 m across: running bond with bricks pushed in and out, bright orange clay
soot  = 0.35       # soot and dirt
vary  = 0.6        # how much one brick differs from the next
t    = tiles(count=(5, 16), row_offset=0.5, gap=0.0045, bevel=0.003, height_var=0.1, wear=0.4, seed=1)
r, q = tile_random(t.id, seed=2).value, tile_random(t.id, seed=3).value
d    = fine_detail(id=t.id, size=0.03, specks=0.45, pits=0.45, cracks=0.2, seed=4)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=5)
face = t.height.smoothstep(0.05, 0.3)
clay = ramp(r, [(0.0, "#b9582c"), (0.33, "#cc6c3b"), (0.67, "#a54a23"), (1.0, "#d9834f")]) * (0.5 + d.tone) * (1 + vary * 0.4 * (q - 0.5))
clay = mix(clay, "#2c2724", soft.smoothstep(0.45, 0.8) * soot * 0.8)
mort = mix("#c2b8a6", "#c2b8a6", 0) * (0.75 + 0.5 * fbm(freq=110, octaves=5, gain=0.9, seed=6))
material(relief=0.013, tile_size=1.2, base=surface(albedo=mix(mort, clay, face), roughness=0.92, height=face * (0.5 + 0.6 * q) + 0.12 * d.height + 0.08 * soft))
