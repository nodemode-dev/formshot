# Oil paint, 30 cm across: short upright dabs in deep greens
thick = 0.6        # thickness of the paint
a    = scratches(count=700, bundle_size=5, bundle_width=0.018, length=(0.03, 0.07), width=0.003, angle=90, angle_spread=25, curve=0.2, profile="round", seed=26)
s    = scatter(count=1600, shape="line", size=0.06, aspect=0.32, scale=(0.5, 1), profile="flat", seed=27)
r    = tile_random(s.id, seed=28).value
n1   = warp(fbm(freq=4, octaves=3, gain=0.5, seed=29), amount=0.1, freq=4, octaves=2, seed=30)
bris = fbm(freq=90, octaves=4, gain=0.8, seed=31)
tone = (0.55 * r + 0.65 * (n1 - 0.5) + 0.22 + 0.15 * a).clamp()
col  = ramp(tone, [(0.0, "#1c3324"), (0.33, "#3f6b3a"), (0.67, "#8a9a45"), (1.0, "#d3b45c")])
material(relief=0.006, tile_size=0.3, base=surface(albedo=col * (0.9 + 0.2 * bris), roughness=0.3 + 0.15 * bris, height=thick * (0.45 * r + 0.5 * a) + 0.12 * n1 + 0.05 * bris))
