# Aa lava, 2 m across: jagged spiny clinkers heaped in rubble, bubbly black and oxidised red, sharp as glass
rust = 0.45        # share of red clinker
p    = rocks(size=0.11, smallest=0.012, large=0.3, amount=1, patchy=0.3, chunky=1, rough=1, rounding=0.1, seed=71)
r    = tile_random(p.id, seed=72).value
v    = worley(scale=55, bend=0.5, seed=73)
v2   = worley(scale=130, bend=0.4, seed=74)
sp   = fbm(freq=22, octaves=6, gain=0.75, mode="ridged", seed=75)
bub  = max((0.33 - v.f1).smoothstep(0, 0.15), 0.6 * (0.3 - v2.f1).smoothstep(0, 0.15))
d    = fine_detail(id=p.id, size=0.02, specks=0.3, pits=0.7, seed=76)
red  = (rust - r + 0.3 * (fbm(freq=6, octaves=6, gain=0.6, seed=77) - 0.5)).smoothstep(0, 0.12)
st   = mix(mix("#4a484c", "#77737a", d.tone), mix("#7d4533", "#ab664a", d.tone), red) * (0.75 + 0.6 * p.height)
st   = mix(st, "#232224", bub * 0.75)
h    = warp(p.height, amount=0.008, freq=20, octaves=4, seed=78) + 0.14 * sp - 0.14 * bub
material(relief=0.085, tile_size=2, base=surface(albedo=st, roughness=0.88 - 0.25 * (1 - red) * sp, height=h + 0.03 * d.height))
