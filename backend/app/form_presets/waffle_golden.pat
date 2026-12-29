# Golden waffle, 15 cm across: deep square pockets, crisp brown rims, syrup lying in some, a dusting of sugar
syrup = 0.45       # share of pockets with syrup
t    = tiles(count=(6, 6), gap=0.05, bevel=0.03, corner=0.012, seed=1)
r    = tile_random(t.id, seed=2).value
pock = t.height
crumb = fbm(freq=50, octaves=6, gain=0.78, seed=3)
pore = scatter(count=1500, size=0.0045, scale=(0.3, 1), softness=1, seed=4)
soft = fbm(freq=5, octaves=6, gain=0.62, seed=5)
bake = (0.55 * (1 - pock) + 0.45 * soft + 0.25 * (crumb - 0.5)).clamp()
col  = ramp(bake, [(0.1, "#e8bd6c"), (0.4, "#d4964a"), (0.7, "#b06a2c"), (1, "#84471d")]) * (0.85 + 0.3 * crumb)
h    = 0.9 * (1 - pock) + 0.08 * crumb - 0.08 * pore
wet  = (syrup - r).smoothstep(0, 0.02) * (0.3 - h).smoothstep(0, 0.05)
sug  = (white_noise(cells=512, seed=6) - 0.82).smoothstep(0, 0.1) * soft.smoothstep(0.48, 0.62) * (1 - pock)
material(relief=0.075, tile_size=0.15, base=surface(albedo=mix(mix(col, "#8a3f0e", wet * 0.85), "#f6f1e8", sug * 0.75), roughness=mix(0.78 + 0.1 * crumb, 0.05, wet), height=mix(h, 0.3, wet)))
