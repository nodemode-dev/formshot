# Crushed velvet, 40 cm across: plum pile pressed this way and that, silver where it lies flat, black where it stands
crush = 0.6        # how strongly the pile is pressed
flow = warp(fbm(freq=6, octaves=6, gain=0.55, seed=1), amount=0.09, freq=5, octaves=4, seed=2)
fold = warp(fbm(freq=9, octaves=5, gain=0.5, mode="ridged", seed=3), amount=0.05, freq=7, octaves=3, seed=4)
lie  = (0.6 * flow + 0.5 * fold).auto_levels()
nap  = aniso_noise(scale=(256, 90), octaves=3, gain=0.8, seed=5)
col  = ramp(lie, [(0.1, "#1f0a22"), (0.4, "#451a4c"), (0.65, "#7a3a80"), (0.9, "#c394c6")])
col  = mix("#4a2050", col, crush * 0.7 + 0.3) * (0.7 + 0.6 * nap)
material(relief=0.012, tile_size=0.4, base=surface(albedo=col, roughness=0.8 - 0.42 * lie.smoothstep(0.5, 1) * crush, height=0.6 * lie + 0.05 * nap))
