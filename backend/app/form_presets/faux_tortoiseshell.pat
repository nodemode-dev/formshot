# Faux tortoiseshell, 40 cm across: painted shell, slanting blots of dark brown bleeding into amber varnish, warm and glassy
dark = 0.5         # share of the dark blots
a    = scatter(count=150, shape="pebble", size=0.09, scale=(0.3, 1), aspect=0.5, angle=38, angle_spread=24, profile="dome", softness=1, rough=0.6, seed=430)
b    = scatter(count=420, shape="pebble", size=0.03, scale=(0.2, 1), aspect=0.5, angle=38, angle_spread=30, profile="dome", softness=1, rough=0.6, seed=437)
wet  = warp(max(a.height, 0.8 * b.height), amount=0.025, freq=9, octaves=4, seed=444).blur(0.003)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=451)
v    = (wet + 0.5 * soft - 0.72 + 0.4 * dark).clamp() * 1.9
fine = fbm(freq=40, octaves=5, gain=0.7, seed=458)
hair = scratches(count=300, length=(0.02, 0.1), width=0.0006, angle_spread=180, curve=0.3, seed=465)
material(relief=0.0006, tile_size=0.4, base=surface(albedo=ramp((v + 0.1 * (fine - 0.5)).clamp(), [(0, "#e8a63c"), (0.2, "#cf7a22"), (0.42, "#93431a"), (0.65, "#4f2415"), (1, "#2c1a14")]), metallic=0, roughness=0.07 + 0.1 * hair + 0.03 * fine, height=0.5 + 0.12 * soft - 0.06 * hair))
