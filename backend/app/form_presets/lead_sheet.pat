# Rolled lead, 1 m across: soft dull sheet, dents and dressing marks, white carbonate runs, a rolled joint
bloom = 0.45       # white carbonate
soft = fbm(freq=4, octaves=5, gain=0.5, seed=1)
dent = scatter(count=160, size=0.03, scale=(0.3, 1), softness=1, rough=0.2, seed=2)
mark = scratches(count=140, length=(0.02, 0.14), width=0.003, angle_spread=60, angle=20, profile="round", curve=0.3, seed=3)
seam = waves(shape="sine", freq=(1, 0)).smoothstep(0.985, 0.998)
run  = aniso_noise(scale=(60, 4), octaves=5, gain=0.68, seed=4)
pat  = fbm(freq=6, octaves=9, gain=0.7, seed=5)
white = (0.5 * run + 0.5 * pat - 0.66 + 0.4 * bloom).smoothstep(0, 0.16)
d    = fine_detail(size=0.02, specks=0.3, pits=0.15, seed=6)
grey = mix("#5a5f64", "#7f858a", 0.6 * pat + 0.4 * d.tone)
material(relief=0.02, tile_size=1.0, base=surface(albedo=mix(grey, "#b9bcba", white * 0.7), metallic=0, roughness=0.55 + 0.2 * white + 0.08 * d.tone, height=0.35 * soft - 0.18 * dent.height - 0.08 * mark + 0.45 * seam + 0.03 * d.height))
