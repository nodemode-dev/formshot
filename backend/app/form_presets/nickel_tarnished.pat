# Nickel, 40 cm across: dull rings and tide marks from old drops
tarnish = 0.5   # dark tarnish
dirt = 0.3         # grime in the hollows and finger marks
n1   = warp(fbm(freq=4, octaves=3, gain=0.5, seed=51), amount=0.06, freq=5, octaves=3, seed=52)
a    = 0.35 + 0.4 * (n1 * 9).fract().pow(2) + 0.35 * (fbm(freq=14, octaves=7, gain=0.7, seed=55) - 0.3)
b    = scratches(count=700, length=(0.01, 0.12), width=0.0008, angle_spread=180, curve=0.3, seed=53)
k    = colonies(size=0.03, amount=0.03 + 0.15 * tarnish, edge=0.7, porosity=0.2, seed=54)
soil = fbm(freq=5, octaves=8, gain=0.67, seed=9)
mark = (soil - 0.8 + 0.5 * dirt).smoothstep(0, 0.2)
col  = mix("#b3aea3", "#d6d1c6", (0.6 * a + 0.4 * b).clamp())
col  = mix(col, "#96907f", (a - 0.7 + 0.45 * tarnish).smoothstep(0, 0.25) * 0.85)
material(relief=0.0012, tile_size=0.4, base=surface(albedo=col, metallic=1, roughness=(0.24 + 0.3 * (a - 0.7 + 0.45 * tarnish).smoothstep(0, 0.25) + 0.15 * k.mask + 0.15 * mark).clamp(), height=0.6 + 0.12 * a - 0.12 * b + 0.05 * k.mask))
