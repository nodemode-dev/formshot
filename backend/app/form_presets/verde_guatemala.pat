# Deep green serpentine marble, 1.5 m across: crushed scales of green in a net of pale talc threads
threads = 0.55     # pale talc threads
flow = vec2(fbm(freq=4, octaves=6, gain=0.6, seed=1) - 0.5, fbm(freq=4, octaves=6, gain=0.6, seed=2) - 0.5)
plate = warp(worley(scale=14, bend=0.8, stretch=3, seed=3).border, by=flow, amount=0.12)
small = warp(worley(scale=44, bend=0.8, stretch=2, seed=4).border, by=flow, amount=0.1)
big  = fbm(freq=3, octaves=9, gain=0.66, seed=5)
d    = fine_detail(size=0.02, specks=0.5, pits=0.06, seed=6)
green = ramp(0.6 * big + 0.4 * small.clamp(), [(0.15, "#0e2a20"), (0.4, "#1d4a37"), (0.6, "#2f6a4e"), (0.8, "#5c9274")]) * (0.55 + 0.9 * d.tone)
web  = max((0.05 - plate).smoothstep(0, 0.05), 0.5 * (0.06 - small).smoothstep(0, 0.06)) * big.smoothstep(0.35, 0.65)
material(relief=0.0006, tile_size=1.5, base=surface(albedo=mix(green, "#a9cbb0", web * threads * 1.1), roughness=0.13 + 0.12 * d.tone, height=0.5 + 0.12 * d.height))
