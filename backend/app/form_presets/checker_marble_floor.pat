# Black and white marble floor, 2 m across: polished squares, each cut from its own block, fine scratches
gloss = 0.7        # how much of the polish is left
t    = tiles(count=(4, 4), gap=0.0012, bevel=0.0015, height_var=0.05, seed=1)
r    = tile_random(t.id, seed=2).value
turn = warp(fbm(freq=3, octaves=9, gain=0.58, mode="ridged", seed=3), amount=0.09, freq=5, octaves=5, seed=4)
turn2 = warp(fbm(freq=4, octaves=9, gain=0.56, mode="ridged", seed=5), amount=0.08, freq=6, octaves=5, seed=6)
d    = fine_detail(id=t.id, size=0.03, specks=0.35, pits=0.06, cracks=0.1, seed=7)
white = mix(mix("#d9d6cf", "#eeebe4", d.tone), "#8b8d90", turn.smoothstep(0.7, 1) * 0.75)
black = mix(mix("#1c1b1c", "#2b2a2a", d.tone), "#a39c92", turn2.smoothstep(0.84, 1) * 0.8)
scuff = scratches(count=260, length=(0.02, 0.2), width=0.0007, angle_spread=180, curve=0.3, breakup=0.4, seed=8)
walk = fbm(freq=3, octaves=6, gain=0.6, seed=9).smoothstep(0.4, 0.7)
face = t.height.smoothstep(0.1, 0.5)
material(relief=0.0012, tile_size=2.0, base=surface(albedo=mix("#4b4843", mix(white, black, t.parity), face),
    roughness=mix(0.8, 0.06 + (1 - gloss) * (0.25 + 0.5 * walk) + 0.25 * scuff + 0.05 * d.tone, face), height=0.9 * t.height + 0.04 * r - 0.05 * scuff + 0.03 * d.height))
