# Oiled oak floor, 2 m across: wide boards with open grain and small knots, tight joints, soft wear along the walked middle
wear = 0.35        # how far the oil has worn off
b    = planks(count=(2, 11), length_var=0.8, gap=0.0016, bevel=0.0025, height_var=0.08, wear=0.3, width_var=0.3, seed=1)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=9, ring_warp=0.4, fiber_scale=260, fiber_strength=0.55, knots=0.25, checks=0.05, seed=2)
r, s = tile_random(b.id, seed=3).value, tile_random(b.id, seed=4).value
walk = fbm(freq=3, octaves=7, gain=0.62, seed=5).smoothstep(0.4, 0.7) * wear
wood = ramp(w.grain, [(0, "#8a5f38"), (0.4, "#a97a4a"), (0.75, "#c0925d"), (1, "#cfa673")]) * mix("#e2cbb0", "#fff6e8", r) * (0.86 + 0.22 * s)
wood = mix(mix(wood, "#4b2e1a", w.knots * 0.75), "#c9b495", walk * 0.6)
material(relief=0.0022, tile_size=2.0, base=surface(albedo=mix(wood, "#2c1e13", b.edge.smoothstep(0.35, 0.95)),
    roughness=0.38 + 0.12 * (1 - w.grain) + 0.3 * walk + 0.2 * b.edge, height=0.75 * b.height + 0.22 * w.height * (1 - b.gap)))
