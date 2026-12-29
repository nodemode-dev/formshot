# Aluminium, 30 cm across: fine straight hairlines
lines = 0.5     # depth of the hairlines
dirt = 0.3         # grime in the hollows and finger marks
a    = aniso_noise(scale=(4, 512), octaves=3, gain=0.8, seed=1)
b    = scratches(count=2400, length=(0.1, 0.5), width=0.0007, angle_spread=1, seed=2)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#b9bbbd", "#dcdddf", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, "#a0a19f", mark * 0.5)
material(relief=0.0006, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.22 + 0.24 * lines * a + 0.06 * b + 0.15 * mark).clamp(), height=0.6 + 0.3 * lines * a - 0.2 * b))
