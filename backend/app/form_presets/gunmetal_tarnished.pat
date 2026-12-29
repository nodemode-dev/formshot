# Gunmetal, 40 cm across: blotched along worn, wandering edges
tarnish = 0.5   # dark tarnish
dirt = 0.3         # grime in the hollows and finger marks
c    = warp(worley(scale=5, bend=0.7, seed=51).border, amount=0.1, freq=5, octaves=5, seed=52)
a    = 1.0 - 1.5 * c + 0.4 * (fbm(freq=9, octaves=8, gain=0.7, seed=55) - 0.5)
b    = scratches(count=700, length=(0.01, 0.12), width=0.0008, angle_spread=180, curve=0.3, seed=53)
k    = colonies(size=0.03, amount=0.03 + 0.15 * tarnish, edge=0.7, porosity=0.2, seed=54)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#878a90", "#a2a6ac", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, "#86827d", (a - 0.7 + 0.45 * tarnish).smoothstep(0, 0.25) * 0.85)
material(relief=0.0012, tile_size=0.4, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.3 * (a - 0.7 + 0.45 * tarnish).smoothstep(0, 0.25) + 0.15 * k.mask + 0.15 * mark).clamp(), height=0.6 + 0.12 * a - 0.12 * b + 0.05 * k.mask))
