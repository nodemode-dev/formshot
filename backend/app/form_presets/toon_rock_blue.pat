# Cartoon rock, 3 m across: small blue-grey cobbled facets with light edges
edges = 0.6        # light edges
a    = worley(scale=10, bend=0.1, seed=44)
b    = worley(scale=21, bend=0.1, seed=45)
r, q = tile_random(a.id, seed=46).value, tile_random(b.id, seed=47).value
h    = 0.5 * r + 0.25 * q + 0.35 * a.border.smoothstep(0, 0.25)
lite = (0.08 - a.border).smoothstep(0, 0.02) * edges
shade = (0.6 * r + 0.4 * q)
col  = ramp(shade, [(0.2, "#5a6b80"), (0.42, "#72859b"), (0.75, "#72859b"), (0.92, "#91a4b8")])
material(relief=0.08, tile_size=3, base=surface(albedo=mix(col, "#91a4b8" * 1.08, lite), roughness=0.8 + 0.1 * q, height=h.blur(0.006)))
