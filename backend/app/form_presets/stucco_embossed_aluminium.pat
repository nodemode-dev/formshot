# Stucco-embossed aluminium, 5 cm across: thin cladding sheet rolled with a crumpled orange-skin pattern, short soft ridges winding everywhere
press = 0.5        # depth of the embossing
a    = warp(fbm(freq=9, octaves=1, mode="ridged", seed=638), amount=0.03, freq=9, octaves=2, seed=645)
b    = warp(fbm(freq=14, octaves=1, seed=652), amount=0.02, freq=12, octaves=2, seed=659)
h    = a.smoothstep(0.45, 0.9) + 0.35 * b
roll = aniso_noise(scale=(300, 5), octaves=3, gain=0.8, seed=666)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=673)
dent = scatter(count=4, size=0.05, scale=(0.4, 1), softness=1, seed=680)
material(relief=0.035, tile_size=0.05, base=surface(albedo=mix("#b4b7b9", "#e4e6e6", 0.4 * h + 0.35 * roll + 0.25 * soft), metallic=1, roughness=0.2 + 0.12 * roll + 0.08 * soft, height=press * h - 0.4 * dent.height + 0.01 * roll))
