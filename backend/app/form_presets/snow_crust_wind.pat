# Wind-packed snow, 1.5 m across: sharp ridges carved by the wind
wind  = 0.6        # height of the ridges
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=1) - 0.5, fbm(freq=3, octaves=3, gain=0.5, seed=2) - 0.5)
rid  = warp(1 - abs(2 * aniso_noise(scale=(4, 16), octaves=5, gain=0.55, seed=3) - 1), by=flow, amount=0.08)
fine = fbm(freq=100, octaves=5, gain=0.92, seed=4)
col  = ramp((0.6 * rid + 0.4 * fine).clamp(), [(0.0, "#c6ced6"), (0.33, "#d5dbe1"), (0.67, "#e2e7eb"), (1.0, "#eef1f3")])
material(relief=0.04, tile_size=1.5, base=surface(albedo=col, roughness=0.72, height=wind * rid.pow(1.6) + 0.04 * fine))
