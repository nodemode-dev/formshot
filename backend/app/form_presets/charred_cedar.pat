# Charred cedar cladding, 1.2 m across: black alligator scales on burnt boards, silver sheen on the ridges, brown where it flaked
flaked = 0.25      # share of char that has flaked away
b    = planks(count=(8, 1), direction="y", joints=False, gap=0.006, bevel=0.004, wear=0.5, height_var=0.1, seed=1)
scale_ = worley(scale=36, stretch=3, along="y", bend=0.4, seed=2)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=8, fiber_scale=220, fiber_strength=0.7, knots=0.15, checks=0.2, seed=3)
plate = scale_.border.smoothstep(0.02, 0.2)
off  = peel_off(height=plate, id=b.id, density=fbm(freq=5, octaves=5, seed=4), amount=0.04 + 0.4 * flaked, size=0.05, stretch=3, direction="y", seed=5)
d    = fine_detail(size=0.02, specks=0.3, pits=0.3, seed=6)
char = mix("#1d1c1c", "#4a494a", plate * (0.2 + 0.9 * d.tone))
brown = ramp(w.grain, [(0, "#38251a"), (1, "#6e4a31")])
material(relief=0.007, tile_size=1.2, base=surface(albedo=mix(mix(char, brown, off.gone), "#0f0e0e", b.gap), roughness=0.55 + 0.25 * off.gone + 0.15 * (1 - plate),
    height=0.5 * b.height + (0.3 * plate + 0.08 * d.height) * (1 - off.gone) * (1 - b.gap) + 0.12 * w.height * off.gone))
