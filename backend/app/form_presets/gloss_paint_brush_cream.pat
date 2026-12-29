# Brushed gloss paint, 40 cm across: long brush strokes set in thick oil gloss
soil = 0.25        # grime and handling
soft = fbm(freq=4, octaves=8, gain=0.66, seed=1)
mark = (soft - 0.8 + 0.5 * soil).smoothstep(0, 0.2)
a    = warp(aniso_noise(scale=(3, 90), octaves=5, gain=0.7, seed=2), amount=0.01, freq=4, octaves=3, seed=3)
b    = warp(aniso_noise(scale=(5, 30), octaves=4, gain=0.6, seed=4), amount=0.02, freq=3, octaves=2, seed=5)
col  = mix("#d8cdb2", "#e8dfc8", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, col * 0.75, mark)
material(relief=0.0022, tile_size=0.4, base=surface(albedo=col, roughness=(0.14 + 0.12 * a + 0.3 * mark).clamp(), height=0.6 * a + 0.4 * b))
