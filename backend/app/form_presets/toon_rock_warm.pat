# Cartoon rock, 3 m across: big sandstone facets with light edges
edges = 0.6        # light edges
flow = vec2(fbm(freq=3, octaves=2, gain=0.4, seed=1) - 0.5, fbm(freq=3, octaves=2, gain=0.4, seed=2) - 0.5)
a    = worley(scale=5, bend=0.1, seed=3)
b    = worley(scale=9, bend=0.1, seed=4)
r, q = tile_random(a.id, seed=5).value, tile_random(b.id, seed=6).value
h    = 0.5 * r + 0.25 * q + 0.35 * a.border.smoothstep(0, 0.25)
lite = (0.08 - a.border).smoothstep(0, 0.02) * edges
shade = (0.6 * r + 0.4 * q)
col  = ramp(shade, [(0.2, "#a5714a"), (0.42, "#bd8a5e"), (0.75, "#bd8a5e"), (0.92, "#d6a87a")])
material(relief=0.08, tile_size=3, base=surface(albedo=mix(col, "#d6a87a" * 1.08, lite), roughness=0.8 + 0.1 * q, height=h.blur(0.006)))
