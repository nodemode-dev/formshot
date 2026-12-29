# Cartoon ice, 3 m across: long pale blue shards with white edges
edges = 0.6        # light edges
a    = worley(scale=9, stretch=3, along="y", bend=0.1, seed=43)
b    = worley(scale=9, bend=0.1, seed=44)
r, q = tile_random(a.id, seed=45).value, tile_random(b.id, seed=46).value
h    = 0.5 * r + 0.25 * q + 0.35 * a.border.smoothstep(0, 0.25)
lite = (0.08 - a.border).smoothstep(0, 0.02) * edges
shade = (0.6 * r + 0.4 * q)
col  = ramp(shade, [(0.2, "#7fc3df"), (0.42, "#a3d9ec"), (0.75, "#a3d9ec"), (0.92, "#cdeef7")])
material(relief=0.08, tile_size=3, base=surface(albedo=mix(col, "#cdeef7" * 1.08, lite), roughness=0.2 + 0.1 * q, height=h.blur(0.006)))
