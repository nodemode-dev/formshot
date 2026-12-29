# Bronze, 30 cm across: coarse slanting scratches from a grinder
lines = 0.5     # depth of the lines
dirt = 0.3         # grime in the hollows and finger marks
a    = scratches(count=520, length=(0.1, 0.4), width=0.003, angle=38, angle_spread=7, seed=31)
b    = scratches(count=380, length=(0.08, 0.3), width=0.0026, angle=122, angle_spread=6, seed=32)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#a98256", "#c9a57a", (0.3 + 0.45 * a + 0.35 * b).clamp())
col  = mix(col, "#8a7a5c", mark * 0.5)
material(relief=0.003, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.22 + 0.2 * lines * (a + b) + 0.15 * mark).clamp(), height=0.6 - 0.7 * lines * (a + 0.7 * b)))
