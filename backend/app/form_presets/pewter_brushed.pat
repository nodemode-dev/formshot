# Pewter, 30 cm across: rubbed in small round swirls with a pad
lines = 0.5     # depth of the lines
dirt = 0.3         # grime in the hollows and finger marks
a    = scratches(count=1500, length=(0.04, 0.1), width=0.0022, angle_spread=180, curve=1.0, seed=23)
b    = scratches(count=300, bundle_size=9, bundle_width=0.03, length=(0.05, 0.12), width=0.0018, angle_spread=180, curve=1.0, seed=24)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#95958f", "#b5b4ae", (0.35 + 0.4 * a + 0.4 * b).clamp())
col  = mix(col, "#86847c", mark * 0.5)
material(relief=0.0022, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.22 * lines * (a + b) + 0.15 * mark).clamp(), height=0.6 - 0.45 * lines * (a + b)))
