# Pressed wool felt, 20 cm across: charcoal and white fibres matted in every direction, a few pale lumps
light = 0.4        # share of white fibre
a    = scratches(count=5000, length=(0.02, 0.09), width=0.001, angle_spread=180, curve=0.9, seed=1)
b    = scratches(count=4500, length=(0.02, 0.09), width=0.001, angle_spread=180, curve=0.9, seed=2)
cloud = fbm(freq=9, octaves=7, gain=0.7, seed=3)
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=4)
nep  = scatter(count=70, size=0.006, scale=(0.3, 1), rough=0.9, seed=5)
grey = mix("#2c2d30", "#5e6065", 0.4 * cloud + 0.35 * fuzz + 0.35 * a)
felt = mix(mix(grey, "#b4b3b0", b * light), "#a7a6a3", nep * 0.5)
material(relief=0.006, tile_size=0.2, base=surface(albedo=felt, roughness=0.96, height=0.45 * cloud + 0.2 * fuzz + 0.2 * a + 0.2 * b + 0.15 * nep))
