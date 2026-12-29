# Coconut husk, 15 cm across: coarse red-brown fibres matted along the nut
matted = 0.5       # crossing fibres
a    = aniso_noise(scale=(110, 5), octaves=5, gain=0.72, seed=1)
b    = scratches(count=int(1400 * matted) + 20, length=(0.05, 0.25), width=0.0022, angle=90, angle_spread=35, curve=0.4, profile="round", seed=2)
c    = scratches(count=500, length=(0.04, 0.2), width=0.0026, angle=90, angle_spread=25, curve=0.5, profile="round", seed=3)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=4)
col  = ramp((0.45 * a + 0.3 * b + 0.25 * soft).clamp(), [(0.1, "#3d2415"), (0.4, "#6e4526"), (0.7, "#99683c"), (1, "#c49a68")])
material(relief=0.014, tile_size=0.15, base=surface(albedo=mix(col, "#c9a274", c * 0.5), roughness=0.9, height=0.4 * a + 0.25 * b + 0.3 * c + 0.2 * soft))
