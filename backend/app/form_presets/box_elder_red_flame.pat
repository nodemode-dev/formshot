# Flame box elder, 50 cm across: creamy white wood shot through with streaks and splashes of raspberry red
red   = 0.5  # how much red
fib  = aniso_noise(scale=(240, 5), octaves=4, gain=0.7, seed=4863)
tongue = warp(aniso_noise(scale=(9, 2), octaves=5, gain=0.62, seed=1209), amount=0.05, freq=4, octaves=4, seed=3563)
hair = warp(aniso_noise(scale=(90, 3), octaves=3, gain=0.7, seed=7598), amount=0.02, freq=4, octaves=3, seed=1336)
ring = 0.5 + 0.5 * sin((warp(gradient(mode="linear", freq=(1, 0)), amount=0.08, freq=2, octaves=2, seed=5434)) * 6.2832 * 13)
stain = (tongue + 0.35 * hair - 0.93 + 0.5 * red).smoothstep(0, 0.3)
core = (stain - 0.55).smoothstep(0, 0.45)
wood = ramp(0.5 * fib + 0.3 * ring + 0.1, [(0.1, "#d8bf92"), (0.6, "#ead9b4"), (1, "#f0e4c6")])
wood = mix(wood, mix("#e09a80", "#a92f33", core), stain * 0.88)
material(relief=0.0004, tile_size=0.5, base=surface(albedo=wood, roughness=0.28 + 0.1 * fib, height=0.5 + 0.1 * fib + 0.04 * ring))
