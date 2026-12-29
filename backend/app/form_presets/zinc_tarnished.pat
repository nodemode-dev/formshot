# Zinc, 40 cm across: dulled in long runs where water stood
tarnish = 0.5   # dark tarnish
dirt = 0.3         # grime in the hollows and finger marks
a    = warp(aniso_noise(scale=(26, 3), octaves=6, gain=0.68, seed=51), amount=0.03, freq=6, octaves=3, seed=52)
b    = scratches(count=700, length=(0.01, 0.12), width=0.0008, angle_spread=180, curve=0.3, seed=53)
k    = colonies(size=0.03, amount=0.03 + 0.15 * tarnish, edge=0.7, porosity=0.2, seed=54)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#9aa1a5", "#bcc2c5", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, "#8c9092", (a - 0.7 + 0.45 * tarnish).smoothstep(0, 0.25) * 0.85)
material(relief=0.0012, tile_size=0.4, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.3 * (a - 0.7 + 0.45 * tarnish).smoothstep(0, 0.25) + 0.15 * k.mask + 0.15 * mark).clamp(), height=0.6 + 0.12 * a - 0.12 * b + 0.05 * k.mask))
