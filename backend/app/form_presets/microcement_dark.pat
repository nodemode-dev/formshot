# Dark microcement, 1.5 m across: a seamless skin of two trowel coats, slate cloud, faint ridges, dead-flat sealer
ridge = 0.5        # trowel ridges
a    = warp(aniso_noise(scale=(6, 26), octaves=6, gain=0.62, seed=1), amount=0.05, freq=4, octaves=3, seed=2)
b    = warp(aniso_noise(scale=(26, 6), octaves=6, gain=0.62, seed=3), amount=0.05, freq=4, octaves=3, seed=4)
cloud = fbm(freq=3, octaves=9, gain=0.66, seed=5)
tone = 0.35 * a + 0.3 * b + 0.4 * cloud
lines = scratches(count=170, length=(0.05, 0.3), width=0.0012, angle_spread=180, curve=0.6, seed=6)
d    = fine_detail(size=0.02, specks=0.3, pits=0.18, seed=7)
col  = ramp(tone, [(0.25, "#383b3d"), (0.5, "#4f5355"), (0.8, "#6f7373")]) * (0.7 + 0.6 * d.tone)
material(relief=0.0018, tile_size=1.5, base=surface(albedo=mix(col, "#8a8d8c", lines * 0.2), roughness=0.55 + 0.14 * cloud + 0.05 * d.tone, height=0.5 * tone + ridge * 0.2 * lines + 0.08 * d.height))
