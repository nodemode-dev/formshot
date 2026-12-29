# Wrinkle finish, 2.5 cm across: red crackle enamel of engine covers and old cameras, tight rounded folds winding close together, soft sheen
fine_ = 0.5        # depth of the wrinkles
a    = warp(fbm(freq=8, octaves=1, mode="ridged", seed=827), amount=0.04, freq=8, octaves=2, seed=834)
b    = warp(fbm(freq=12, octaves=1, mode="ridged", seed=841), amount=0.03, freq=9, octaves=2, seed=848)
h    = (0.6 * a.smoothstep(0.35, 0.95) + 0.5 * b.smoothstep(0.4, 0.95)).clamp()
soft = fbm(freq=4, octaves=7, gain=0.65, seed=855)
dust = (1 - h).smoothstep(0.5, 1) * soft.smoothstep(0.45, 0.7)
grit = fbm(freq=100, octaves=3, gain=0.9, seed=862)
wear = (h - 0.75).smoothstep(0, 0.2) * soft.smoothstep(0.52, 0.66)
material(relief=0.03, tile_size=0.025, base=surface(albedo=mix(mix(mix("#7c1a1a", "#b52c28", 0.6 * h + 0.4 * grit), "#a08672", dust * 0.4), "#d2675c", wear * 0.6), metallic=0, roughness=0.34 + 0.12 * grit + 0.25 * dust - 0.08 * wear, height=(0.4 + fine_) * h + 0.02 * grit))
