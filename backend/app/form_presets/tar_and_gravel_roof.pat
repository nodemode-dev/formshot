# Tar and gravel roof, 1.6 m across: flat roof with pea gravel swept thin over black bitumen, bare shiny tar in patches with blisters and wandering ridges
bare = 0.45        # how much tar lies bare
dust = 0.3         # dust on the tar
f    = fbm(freq=3, octaves=7, gain=0.62, seed=1601)
keep1 = (f - 0.30 - 0.30 * bare + 0.12 * fbm(freq=30, octaves=4, seed=1602)).smoothstep(0, 0.12)
p    = rocks(density=0.05 + 0.95 * keep1, size=0.013, smallest=0.005, large=0.6, amount=0.95, patchy=0.3, chunky=0.6, rough=0.3, rounding=0.6, seed=1603)
blis = scatter(count=26, size=0.05, scale=(0.3, 1), softness=1, outline="natural", seed=1604).height
seam = fractures(mode="lines", count=3, width=0.012, wiggle=0.35, branches=0, rough=0.3, seed=1605).depth
own  = tile_random(p.id, seed=1606).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.4, seed=1607)
on   = (1 - p.ground)
tar  = mix("#262524", "#3c3a37", fbm(freq=8, octaves=8, gain=0.68, seed=1608)) * (0.7 + 0.6 * d.tone)
tar  = mix(tar, "#8c8373", dust * fbm(freq=6, octaves=9, gain=0.7, seed=1609).smoothstep(0.4, 0.7))
wall = mix(tar, ramp(own, ["#8d877b", "#b3aa99", "#cfc8b9", "#9b8468", "#6f6b66"]) * (0.6 + 0.7 * d.tone), on)
material(relief=0.02, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.35 + 0.3 * dust, 0.88, on), height=0.75 * p.height * on + 0.35 * blis + 0.3 * seam + 0.04 * d.height))
