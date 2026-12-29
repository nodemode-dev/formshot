# Copper, 30 cm across: short broken strokes of a wire brush
lines = 0.5     # depth of the lines
dirt = 0.3         # grime in the hollows and finger marks
a    = scratches(count=1400, bundle_size=5, bundle_width=0.012, length=(0.02, 0.07), width=0.002, angle=60, angle_spread=14, curve=0.1, seed=29)
b    = fbm(freq=6, octaves=7, gain=0.66, seed=30)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#c5805a", "#e2a884", (0.55 * a + 0.45 * b).clamp())
col  = mix(col, "#8a5a3e", mark * 0.5)
material(relief=0.0025, tile_size=0.3, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.2 * lines * a + 0.12 * b + 0.15 * mark).clamp(), height=0.6 - 0.8 * lines * a))
