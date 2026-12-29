# Walnut burl veneer, 80 cm across: swirling clusters of bird's eyes, black threads, book-matched down the middle, high gloss
eyes = 0.5         # density of the small eyes
flow = vec2(fbm(freq=4, octaves=6, gain=0.6, seed=1) - 0.5, fbm(freq=4, octaves=6, gain=0.6, seed=2) - 0.5)
hill = warp(fbm(freq=3, octaves=4, gain=0.42, seed=3), by=flow, amount=0.16)
line = 0.5 + 0.5 * sin(hill * 6.2832 * 11)
spot = scatter(density=hill.smoothstep(0.4, 0.62), count=int(150 + 700 * eyes), size=0.016, scale=(0.3, 1), softness=1, evenness=0.3, seed=4)
fib  = warp(fbm(freq=50, octaves=5, gain=0.8, seed=5), by_slope=hill, amount=0.02)
tone = 0.45 * line + 0.2 * fib + 0.45 * hill
half = ramp(tone, [(0.2, "#2f1a10"), (0.4, "#5e3820"), (0.6, "#8f5d35"), (0.85, "#c1905a")])
half = mix(half, "#2a160c", spot.height.smoothstep(0.1, 0.5) * 0.65)
half = mix(half, "#d0a069", spot.height.smoothstep(0.7, 1) * 0.5)
burl = mirror(half, axis="x")
material(relief=0.0004, tile_size=0.8, base=surface(albedo=burl, roughness=0.09 + 0.06 * mirror(fib, axis="x"), height=0.5 + 0.12 * mirror(fib, axis="x")))
