# Shale scree, 1 m across: thin blue-grey splinters and plates of slate slid down a slope, all lying one way
slide = 0.6        # how far the splinters have lined up
a    = debris(size=0.13, smallest=0.012, wide=0.24, amount=2, small=0.7, split=1, chips=0.35, angle=72, stray=1 - 0.75 * slide, bend=0, torn=0.25, chipped=0.1, patchy=0.2, seed=71)
r, k = tile_random(a.id, seed=72).value, tile_random(a.id, seed=73).value
d    = fine_detail(id=a.id, size=0.03, specks=0.3, pits=0.2, cracks=0.3, seed=74)
g    = rocks(size=0.015, smallest=0.003, large=0.3, amount=1, chunky=0.2, rough=0.3, seed=75)
sl   = ramp(r, ["#5b646c", "#747d84", "#4c545c", "#8b8f90", "#66696f", "#7c7268"]) * (0.6 + 0.75 * d.tone)
sl   = mix(sl, "#8f6446", (k - 0.8).smoothstep(0, 0.1) * d.tint * 0.8)
low  = mix("#4a4d50", "#6d6e6d", tile_random(g.id, seed=76).value)
material(relief=0.055, tile_size=1, base=surface(albedo=mix(low, sl, a.cover), roughness=0.75 - 0.15 * k, height=mix(0.12 * g.height, 0.15 + 0.8 * a.height + 0.03 * d.height, a.cover)))
