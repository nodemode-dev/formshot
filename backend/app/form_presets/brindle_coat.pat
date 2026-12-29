# Brindle dog coat, 30 cm across: broken dark bars that fork and flicker through a fawn coat, tight smooth hair
bars = 0.8         # strength of the bars
flow = vec2(fbm(freq=3, octaves=3, gain=0.5, seed=351) - 0.5, 0.35 * (fbm(freq=4, octaves=3, gain=0.5, seed=352) - 0.5))
hair = warp(aniso_noise(scale=(220, 24), octaves=3, gain=0.75, seed=353), by=flow, amount=0.05)
tuft = warp(aniso_noise(scale=(44, 16), octaves=3, gain=0.6, seed=354), by=flow, amount=0.05)

bow  = fbm(freq=2, octaves=2, gain=0.4, seed=355)
lay  = warp(aniso_noise(scale=(7, 34), octaves=2, gain=0.55, seed=356), by=vec2(0 * bow, bow - 0.5), amount=0.2)
rip  = fbm(freq=16, octaves=4, gain=0.6, seed=357)
bar  = (lay + 0.22 * (rip - 0.5)).smoothstep(0.5, 0.6)
bar  = warp(bar, by=vec2(0.15 * (tuft - 0.5), hair - 0.5), amount=0.035)
fawn = mix("#b07a45", "#d9ad75", 0.6 * tuft + 0.3 * bow)
col  = mix(fawn, "#3a2b23", bar * bars) * (0.6 + 0.7 * hair)
material(relief=0.008, tile_size=0.3, base=surface(albedo=col, roughness=0.48 + 0.2 * hair, height=0.55 * hair + 0.35 * tuft))
