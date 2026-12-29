# Wind-rippled sand, 1.5 m across: sharp-backed ripples that fork and join, coarse pale grains on the crests, dark dust in the troughs
wind = 0.6         # height of the ripples
flow = vec2(fbm(freq=3, octaves=2, gain=0.35, seed=1) - 0.5, fbm(freq=3, octaves=2, gain=0.35, seed=2) - 0.5)
saw  = warp(waves(shape="saw", freq=(2, 17)), by=flow, amount=0.14)
rip  = (saw.smoothstep(0, 0.78) * (1 - saw.smoothstep(0.78, 1))).blur(0.002)
slow = fbm(freq=3, octaves=4, gain=0.5, seed=3)
sand = fbm(freq=128, octaves=5, gain=1.0, seed=4)
spec = (white_noise(cells=512, seed=5) - 0.94).smoothstep(0, 0.02)
col  = palette(colors=[(0, "#c49a66"), (0.5, "#d3ae7c"), (0.8, "#b88b58"), (1, "#e0c396")], size=0.15, detail=0.7, seed=6) * (0.6 + 0.45 * sand + 0.25 * rip)
material(relief=0.022, tile_size=1.5, base=surface(albedo=mix(col, "#7d5e40", spec * 0.6), roughness=0.93, height=wind * rip * (0.6 + 0.6 * slow) + 0.3 * slow + 0.03 * sand))
