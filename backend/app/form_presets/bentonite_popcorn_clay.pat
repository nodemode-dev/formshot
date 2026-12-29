# Popcorn bentonite, 80 cm across: swelling clay dried to crusty cauliflower lumps with deep cracks, grey-green with violet tints
swell = 0.6        # how far the lumps have swollen
a    = worley(scale=9, bend=0.35, seed=71)
b    = worley(scale=26, bend=0.4, seed=72)
c    = worley(scale=70, bend=0.3, seed=73)
q, r = tile_random(a.id, seed=74).value, tile_random(b.id, seed=75).value
la   = 1 - (a.f1 * 1.15).clamp().pow(2.2)
lb   = 1 - (b.f1 * 1.1).clamp().pow(2)
lc   = 1 - (c.f1 * 1.1).clamp().pow(2)
h    = swell * la * (0.7 + 0.5 * q) + 0.42 * lb * (0.6 + 0.6 * r) + 0.13 * lc
gap  = (0.12 - a.border).smoothstep(0, 0.12)
d    = fine_detail(size=0.015, specks=0.4, pits=0.6, seed=76)
clay = palette(colors=[(0, "#8f927f"), (0.4, "#a5a48f"), (0.7, "#8d8288"), (0.9, "#b9b39c")], size=0.15, seed=77) * (0.5 + 0.9 * d.tone + 0.12 * r)
material(relief=0.09, tile_size=0.8, base=surface(albedo=mix(clay, "#58554a", max(gap * 0.7, (0.06 - b.border).smoothstep(0, 0.06) * 0.35)), roughness=0.96, height=h - 0.25 * gap + 0.05 * d.height))
