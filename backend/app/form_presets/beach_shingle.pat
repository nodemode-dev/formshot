# Beach shingle, 1 m across: flat sea-worn stones
dust  = 0.3        # pale dust
p    = rocks(size=0.11, smallest=0.0242, large=0.6, amount=1, patchy=0.2, chunky=0.4, rough=0.1, rounding=1, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
d    = fine_detail(id=p.id, size=0.015, specks=0.4, pits=0.2, seed=4)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=5)
col  = ramp(r, [(0.0, "#8d8b88"), (0.33, "#a9a5a0"), (0.67, "#6f6e6d"), (1.0, "#c7c1b8")]) * (0.6 + 0.65 * d.tone + 0.15 * f)
col  = mix(mix(col, "#c7c1b8", soft.smoothstep(0.45, 0.75) * dust), "#6f6e6d" * 0.75, p.ground)
material(relief=0.0825, tile_size=1, base=surface(albedo=col, roughness=(0.62 + 0.1 * d.tone).clamp(), height=p.height + 0.01 * d.height))
