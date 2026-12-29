# Quarter-sawn oak, 60 cm across: silver ray flakes slashing across dead straight grain, the tiger oak of old sideboards
flakes= 0.6  # how many ray flakes
fumed = 0.3  # darkened by ammonia fumes
fib  = aniso_noise(scale=(170, 2), octaves=4, gain=0.7, seed=1127)

fine = scratches(count=5000, length=(0.02, 0.07), width=0.0011, angle=90, angle_spread=2, seed=6329)
where = fbm(freq=4, octaves=4, gain=0.5, seed=3035).smoothstep(0.3, 0.65)
ray  = scatter(count=int(120 + 420 * flakes), density=0.35 + 0.65 * where, shape="line", size=0.075, scale=(0.15, 1), aspect=0.13, angle=22, angle_spread=26, profile="dome", rough=0.9, seed=7126)
bit  = scatter(count=1500, shape="line", size=0.02, scale=(0.3, 1), aspect=0.16, angle=18, angle_spread=30, profile="dome", rough=0.9, seed=7448)
fl   = max(warp(ray.height, amount=0.012, freq=9, octaves=3, seed=8682), 0.6 * bit.height).smoothstep(0.12, 0.5)
gold = ramp(fib, [(0.1, "#8f6335"), (0.5, "#b1834c"), (0.9, "#caa066")])
dark = ramp(fib, [(0.1, "#4e3821"), (0.9, "#80613d")])
wood = mix(mix(gold, dark, fumed), "#2f1e10", fine * 0.55 * (1 - fl))
wood = mix(wood, mix("#dcbf8c", "#a88b61", fumed), fl * 0.72)
material(relief=0.0007, tile_size=0.6, base=surface(albedo=wood, roughness=0.46 - 0.2 * fl + 0.12 * fine, height=0.5 + 0.16 * fl - 0.2 * fine * (1 - fl) + 0.05 * fib))
