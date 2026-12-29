# Brushed stainless steel, 30 cm across: long hairlines of uneven depth, a few cross scratches and finger smears
smears = 0.4       # finger marks
a    = aniso_noise(scale=(4, 512), octaves=3, gain=0.8, seed=1)
b    = scratches(count=2600, length=(0.1, 0.5), width=0.0007, angle_spread=1, seed=2)
x    = scratches(count=40, length=(0.02, 0.12), width=0.0008, angle_spread=180, curve=0.2, seed=3)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=4)
smear_ = fbm(freq=7, octaves=6, gain=0.66, seed=5).smoothstep(0.52, 0.7) * smears
col  = mix("#a9abad", "#cfd1d2", 0.5 * a + 0.3 * b + 0.2 * soft)
material(relief=0.0006, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=0.26 + 0.14 * a + 0.1 * smear_ + 0.06 * b, height=0.6 + 0.25 * a - 0.2 * b - 0.3 * x))
