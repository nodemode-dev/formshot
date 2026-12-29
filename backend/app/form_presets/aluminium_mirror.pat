# Aluminium, 30 cm across: polished, with hairline swirls from the cloth
swirls = 0.4    # fine scratches from polishing
dirt = 0.3         # grime in the hollows and finger marks
a    = scratches(count=1800, length=(0.01, 0.06), width=0.0005, angle_spread=180, curve=0.6, seed=1)
b    = fbm(freq=5, octaves=6, gain=0.6, seed=2)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#b9bbbd", "#dcdddf", (0.7 + 0.3 * b).clamp())
col  = mix(col, "#a0a19f", mark * 0.5)
material(relief=0.0004, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.05 + 0.2 * swirls * a + 0.05 * b + 0.15 * mark).clamp(), height=0.6 - 0.3 * swirls * a + 0.05 * b))
