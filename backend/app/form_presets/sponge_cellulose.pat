# Kitchen sponge, 8 cm across: yellow cellulose with open pores of every size, thin torn webs between them
open_ = 0.5        # openness
a    = worley(scale=13, bend=0.5, seed=1)
b    = worley(scale=30, bend=0.5, seed=2)
c    = worley(scale=70, bend=0.5, seed=3)
ra, rb = tile_random(a.id, seed=4).value, tile_random(b.id, seed=5).value
h1   = (0.42 + 0.2 * open_ - a.f1).smoothstep(0, 0.16) * (ra - 0.45).smoothstep(0, 0.05)
h2   = (0.42 + 0.2 * open_ - b.f1).smoothstep(0, 0.16) * (rb - 0.3).smoothstep(0, 0.05)
h3   = (0.4 - c.f1).smoothstep(0, 0.16)
hole = max(h1, max(0.7 * h2, 0.35 * h3))
fine = fbm(freq=100, octaves=4, gain=0.9, seed=6)
col  = mix(mix("#d9b13c", "#f2d671", fine), "#8a6417", hole.pow(1.3) * 0.85)
material(relief=0.045, tile_size=0.08, base=surface(albedo=col, roughness=0.93, height=0.95 - 0.85 * hole + 0.04 * fine))
