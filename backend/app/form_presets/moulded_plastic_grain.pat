# Moulded plastic with a haircell grain, 8 cm across: charcoal ABS, matt valleys, slightly glossy worms, a scuff
scuff = 0.3        # pale scuff marks
w    = warp(fbm(freq=40, octaves=2, gain=0.45, mode="ridged", seed=1), amount=0.012, freq=30, octaves=2, seed=2)
cell = w.smoothstep(0.35, 0.75)
fine = fbm(freq=128, octaves=3, gain=0.9, seed=3)
scr  = scratches(count=int(130 * scuff), length=(0.02, 0.14), width=0.0011, angle_spread=90, breakup=0.4, seed=4)
soft = fbm(freq=4, octaves=5, seed=5)
col  = mix("#2f3133", "#424548", 0.5 * cell + 0.3 * fine + 0.2 * soft)
material(relief=0.0045, tile_size=0.08, base=surface(albedo=mix(col, "#8a8c8d", scr * 0.6), roughness=0.62 - 0.16 * cell + 0.06 * fine, height=0.8 * cell + 0.08 * fine - 0.2 * scr))
