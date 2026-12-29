# Oil paint, 30 cm across: long sweeping curves of blue and white
thick = 0.6        # thickness of the paint
a    = scratches(count=260, bundle_size=7, bundle_width=0.03, length=(0.2, 0.5), width=0.004, angle_spread=30, curve=1.0, profile="round", seed=27)
s    = scatter(count=260, shape="line", size=0.2, aspect=0.2, scale=(0.5, 1), profile="flat", seed=28)
r    = tile_random(s.id, seed=29).value
n1   = warp(fbm(freq=4, octaves=3, gain=0.5, seed=30), amount=0.1, freq=4, octaves=2, seed=31)
bris = fbm(freq=90, octaves=4, gain=0.8, seed=32)
tone = (0.55 * r + 0.65 * (n1 - 0.5) + 0.22 + 0.15 * a).clamp()
col  = ramp(tone, [(0.0, "#1f3a6b"), (0.33, "#3f6aa3"), (0.67, "#8fb0cf"), (1.0, "#e3e2d8")])
material(relief=0.006, tile_size=0.3, base=surface(albedo=col * (0.9 + 0.2 * bris), roughness=0.3 + 0.15 * bris, height=thick * (0.45 * r + 0.5 * a) + 0.12 * n1 + 0.05 * bris))
