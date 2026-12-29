# Oil paint, 30 cm across: thick knife strokes in orange, rose and violet
thick = 0.6        # thickness of the paint
a    = scratches(count=260, bundle_size=7, bundle_width=0.03, length=(0.06, 0.2), width=0.004, angle_spread=180, curve=0.5, profile="round", seed=1)
s    = scatter(count=700, shape="line", size=0.12, aspect=0.32, scale=(0.5, 1), profile="flat", seed=2)
r    = tile_random(s.id, seed=3).value
n1   = warp(fbm(freq=4, octaves=3, gain=0.5, seed=4), amount=0.1, freq=4, octaves=2, seed=5)
bris = fbm(freq=90, octaves=4, gain=0.8, seed=6)
tone = (0.55 * r + 0.65 * (n1 - 0.5) + 0.22 + 0.15 * a).clamp()
col  = ramp(tone, [(0.0, "#4a2a5a"), (0.33, "#b2425a"), (0.67, "#e07f3e"), (1.0, "#f2cf7a")])
material(relief=0.006, tile_size=0.3, base=surface(albedo=col * (0.9 + 0.2 * bris), roughness=0.3 + 0.15 * bris, height=thick * (0.45 * r + 0.5 * a) + 0.12 * n1 + 0.05 * bris))
