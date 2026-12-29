# Basalt chippings, 80 cm across: coarse broken basalt
dust  = 0.3        # pale dust
p    = rocks(size=0.1, smallest=0.012, large=0.5, amount=1, patchy=0.2, chunky=0.65, rough=0.5, rounding=0, seed=14)
r, f = tile_random(p.id, seed=15).value, tile_random(p.face, seed=16).value
d    = fine_detail(id=p.id, size=0.015, specks=0.4, pits=0.2, seed=17)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=18)
col  = ramp(r, [(0.0, "#35373a"), (0.33, "#424448"), (0.67, "#2a2c2f"), (1.0, "#505257")]) * (0.6 + 0.65 * d.tone + 0.15 * f)
col  = mix(mix(col, "#505257", soft.smoothstep(0.45, 0.75) * dust), "#2a2c2f" * 0.75, p.ground)
material(relief=0.0375, tile_size=0.8, base=surface(albedo=col, roughness=(0.86 + 0.1 * d.tone).clamp(), height=p.height + 0.01 * d.height))
