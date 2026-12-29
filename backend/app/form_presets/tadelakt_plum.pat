# Tadelakt, 80 cm across: soap-polished lime in deep plum, stone-burnished tracks, pinholes, soft undulation, a wet sheen
sheen = 0.6        # soap polish
hill = fbm(freq=5, octaves=3, gain=0.45, seed=1)
cloud = fbm(freq=6, octaves=9, gain=0.67, seed=2)
track = scratches(count=700, length=(0.03, 0.14), width=0.006, angle_spread=180, curve=0.7, profile="round", seed=3)
pin  = scatter(density=cloud.smoothstep(0.4, 0.7), count=900, size=0.0016, scale=(0.4, 1), softness=1, seed=4)
hair = fractures(mode="network", scale=16, width=0.0007, wiggle=0.5, branches=0.4, seed=5).depth
col  = ramp(0.7 * cloud + 0.3 * track, [(0.2, "#3f2030"), (0.45, "#5f3446"), (0.7, "#80505f"), (0.9, "#a27481")])
col  = mix(col, "#2a141f", max(pin * 0.7, hair.smoothstep(0.3, 0.7) * 0.35))
material(relief=0.006, tile_size=0.8, base=surface(albedo=col, roughness=0.46 - 0.3 * sheen + 0.14 * cloud + 0.06 * (1 - track), height=0.75 * hill + 0.05 * track - 0.12 * pin - 0.03 * hair))
