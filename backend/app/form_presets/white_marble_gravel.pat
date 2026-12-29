# White marble chippings, 80 cm across: sharp white chips
dust  = 0.3        # pale dust
p    = rocks(size=0.05, smallest=0.011, large=0.6, amount=1, patchy=0.2, chunky=0.65, rough=0.5, rounding=0, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
d    = fine_detail(id=p.id, size=0.015, specks=0.4, pits=0.2, seed=4)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=5)
col  = ramp(r, [(0.0, "#dad7d0"), (0.33, "#e8e5df"), (0.67, "#c8c5be"), (1.0, "#f0eee9")]) * (0.6 + 0.65 * d.tone + 0.15 * f)
col  = mix(mix(col, "#f0eee9", soft.smoothstep(0.45, 0.75) * dust), "#c8c5be" * 0.75, p.ground)
material(relief=0.0375, tile_size=0.8, base=surface(albedo=col, roughness=(0.86 + 0.1 * d.tone).clamp(), height=p.height + 0.01 * d.height))
