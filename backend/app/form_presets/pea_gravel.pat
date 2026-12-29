# Pea gravel, 60 cm across: small rounded stones
dust  = 0.3        # pale dust
p    = rocks(size=0.045, smallest=0.0099, large=0.6, amount=1, patchy=0.2, chunky=0.65, rough=0.1, rounding=0.9, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
d    = fine_detail(id=p.id, size=0.015, specks=0.4, pits=0.2, seed=4)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=5)
col  = ramp(r, [(0.0, "#a08a6c"), (0.33, "#c1ad8f"), (0.67, "#7f7265"), (1.0, "#d9ccb5")]) * (0.6 + 0.65 * d.tone + 0.15 * f)
col  = mix(mix(col, "#d9ccb5", soft.smoothstep(0.45, 0.75) * dust), "#7f7265" * 0.75, p.ground)
material(relief=0.0338, tile_size=0.6, base=surface(albedo=col, roughness=(0.62 + 0.1 * d.tone).clamp(), height=p.height + 0.01 * d.height))
