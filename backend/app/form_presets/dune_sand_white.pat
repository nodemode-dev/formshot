# Fine white sand, 1.5 m across: thin even ripples
wind  = 0.5        # height of the ripples
flow = vec2(fbm(freq=3, octaves=2, gain=0.4, seed=1) - 0.5, fbm(freq=3, octaves=2, gain=0.4, seed=2) - 0.5)
rip  = warp(waves(shape="sine", freq=(3, 26)), by=flow, amount=0.12).pow(1.5)
slow = fbm(freq=3, octaves=4, gain=0.5, seed=3)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=4)
tone = (0.3 * rip + 0.3 * slow + 0.4 * sand).clamp()
col  = ramp(tone, [(0.0, "#cbbfa7"), (0.33, "#d9cfba"), (0.67, "#e5dcc9"), (1.0, "#eee7d8")])
material(relief=0.014, tile_size=1.5, base=surface(albedo=col, roughness=0.93, height=wind * rip * (0.5 + 0.6 * slow) + 0.3 * slow + 0.04 * sand))
