# Satin spar selenite, 15 cm across: white gypsum of long pearly fibres with a wandering sheen and a few clean breaks across

sheen = 0.6        # strength of the moving sheen
bend = vec2(0.4 * (fbm(freq=2, octaves=3, seed=3401) - 0.5), 0.1 * (fbm(freq=2, octaves=3, seed=3402) - 0.5))
fib = warp(aniso_noise(scale=(150, 2), octaves=3, gain=0.65, seed=3403), by=bend, amount=0.15)
rod_ = warp(aniso_noise(scale=(22, 1), octaves=2, gain=0.5, seed=3404), by=bend, amount=0.15)
glow = warp(waves(shape="sine", freq=(1, 2)), amount=0.09, freq=3, octaves=3, seed=3405)
streak = warp(aniso_noise(scale=(60, 5), octaves=3, gain=0.6, seed=3406), by=bend, amount=0.15)
split_ = scratches(count=26, length=(0.1, 0.45), width=0.0035, width_var=0.8, angle=90, angle_spread=3, seed=3407)
snap = fractures(mode="lines", count=2, angle=0, angle_spread=10, width=0.003, wiggle=0.25, branches=0.3, rough=0.6, seed=3418).depth
d = fine_detail(size=0.015, specks=0.15, pits=0.02, seed=3409)
v = 0.35 * fib + 0.25 * rod_ + 0.4 * (0.5 + sheen * (glow - 0.5) * 1.6) + 0.3 * (streak - 0.5)
stone = ramp(v, [(0.12, "#a99d8d"), (0.35, "#cfc6b8"), (0.55, "#e6e0d5"), (0.8, "#f0eee8")])
stone = mix(stone, "#8f8474", 0.5 * split_ + 0.5 * snap) * (0.88 + 0.24 * d.tone)
material(relief=0.012, tile_size=0.15, base=surface(albedo=stone, roughness=0.22 + 0.16 * fib, height=0.4 + 0.2 * rod_ + 0.1 * fib - 0.12 * split_ - 0.15 * snap + 0.02 * d.height))
