# Bead-blasted aluminium, 20 cm across: an even satin of tiny round dents, soft handling marks, two bright scratches
marks = 0.3        # handling marks
a    = scatter(count=9000, size=0.004, scale=(0.5, 1), softness=1, evenness=0.2, seed=1)
b    = scatter(count=9000, size=0.0028, scale=(0.5, 1), softness=1, evenness=0.2, seed=2)
soft = fbm(freq=5, octaves=6, gain=0.62, seed=3)
scr  = scratches(count=5, length=(0.1, 0.3), width=0.0014, angle_spread=90, curve=0.2, seed=4)
dent = max(a.height, 0.7 * b.height)
col  = mix("#a9acae", "#c9cccd", 0.4 * (1 - dent) + 0.4 * soft + 0.2 * fbm(freq=128, octaves=3, gain=0.9, seed=5))
material(relief=0.0024, tile_size=0.2, base=surface(albedo=mix(col, "#e4e5e5", scr * 0.6), metallic=1, roughness=0.44 + 0.08 * dent + 0.16 * marks * soft.smoothstep(0.5, 0.7) - 0.2 * scr, height=0.8 - 0.45 * dent - 0.4 * scr))
