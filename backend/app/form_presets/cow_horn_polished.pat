# Polished cow horn, 15 cm across: smoky layers of cream, honey and black flowing through a glassy surface
black = 0.5        # share of black
flow = vec2(fbm(freq=2, octaves=3, gain=0.4, seed=2561) - 0.5, fbm(freq=2, octaves=3, gain=0.4, seed=2562) - 0.5)
lay  = warp(aniso_noise(scale=(8, 2), octaves=2, gain=0.4, seed=2563), by=flow, amount=0.2)
fib  = warp(aniso_noise(scale=(120, 4), octaves=4, gain=0.7, seed=2564), by=flow, amount=0.2)
ring = 0.5 + 0.5 * sin((lay * 2 + 0.3 * fib) * 40)
tone = lay + 0.16 * (fib - 0.5) + 0.04 * (ring - 0.5) + 0.3 * (black - 0.6)
col  = ramp(tone, [(0.26, "#efe2c4"), (0.4, "#d9b887"), (0.5, "#a3754a"), (0.6, "#4f382a"), (0.72, "#282322")])
flake = scatter(count=60, size=0.03, scale=(0.3, 1), shape="line", aspect=0.06, angle=90, angle_spread=16, softness=0.6, seed=2565).height
hairl = scratches(count=120, length=(0.04, 0.25), width=0.0007, angle_spread=180, curve=0.2, seed=2566)
material(relief=0.0015, tile_size=0.15, base=surface(albedo=mix(col, "#e6d6b4", flake * 0.35) * (0.86 + 0.24 * fib), roughness=0.1 + 0.08 * fib + 0.12 * hairl, height=0.4 * lay + 0.12 * fib - 0.1 * hairl))
