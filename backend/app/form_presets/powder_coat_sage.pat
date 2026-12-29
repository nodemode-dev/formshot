# Powder coat, 15 cm across: a fine leathery skin
soil = 0.25        # grime and handling
soft = fbm(freq=4, octaves=8, gain=0.66, seed=1)
mark = (soft - 0.8 + 0.5 * soil).smoothstep(0, 0.2)
a    = fbm(freq=56, octaves=3, gain=0.45, seed=2)
b    = fbm(freq=128, octaves=2, gain=0.8, seed=3)
col  = mix("#7f8c78", "#909c89", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, col * 0.75, mark)
material(relief=0.0009, tile_size=0.15, base=surface(albedo=col, roughness=(0.36 + 0.1 * a + 0.2 * mark).clamp(), height=0.8 * a + 0.12 * b))
