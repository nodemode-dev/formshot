# Zinc, 30 cm across: brushed twice, lines crossing at right angles
lines = 0.5     # depth of the lines
dirt = 0.3         # grime in the hollows and finger marks
a    = aniso_noise(scale=(6, 130), octaves=4, gain=0.8, seed=21)
b    = aniso_noise(scale=(130, 6), octaves=4, gain=0.8, seed=22)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#9aa1a5", "#bcc2c5", (0.5 * a + 0.5 * b).clamp())
col  = mix(col, "#8c9092", mark * 0.5)
material(relief=0.003, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.2 * lines * (a + b) + 0.15 * mark).clamp(), height=0.3 + 0.5 * lines * (a + b)))
