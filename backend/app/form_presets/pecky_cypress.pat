# Pecky cypress, 90 cm across: long burnt-out pockets eaten through straw-coloured boards by a fungus of the living tree
pecks = 0.5  # how many pockets
b    = planks(count=(4, 1), direction="y", joints=False, gap=0.004, bevel=0.004, height_var=0.05, wear=0.3, seed=740)
w    = wood_grain(uv=b.uv, id=b.id, ring_scale=9, ring_warp=0.4, fiber_scale=230, fiber_strength=0.6, knots=0.05, checks=0.1, seed=3726)
area = fbm(freq=3, octaves=3, gain=0.5, seed=5944).smoothstep(0.3, 0.65)
p    = scatter(count=int(30 + 200 * pecks), density=0.15 + 0.85 * area, shape="leaf", size=0.06, scale=(0.25, 1), aspect=0.2, angle=90, angle_spread=8, profile="dome", rough=0.9, seed=4217)
d    = fine_detail(id=b.id, size=0.02, specks=0.3, pits=0.3, seed=1835)
pit  = (p.height + 0.25 * (w.grain - 0.5)).smoothstep(0.14, 0.3) * (1 - b.gap)
halo = p.height.blur(0.006).smoothstep(0.02, 0.25)
r    = tile_random(b.id, seed=5141).value
wood = ramp(w.grain, [(0, "#a5783f"), (0.5, "#c9a063"), (1, "#e2c48d")]) * (0.84 + 0.22 * r) * (0.8 + 0.4 * d.tone)
wood = mix(mix(wood, "#8a5629", halo * 0.55), mix("#2e1b10", "#6a4123", d.tone * w.grain), pit)
material(relief=0.012, tile_size=0.9, base=surface(albedo=mix(wood, "#22170f", b.gap), roughness=0.66 + 0.2 * pit, height=0.8 * b.height + 0.08 * w.height - pit * (0.45 + 0.2 * p.height - 0.15 * d.tone)))
