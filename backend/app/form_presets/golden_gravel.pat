# Golden gravel, 60 cm across: broad flat flinty golden stones
dust  = 0.3        # pale dust
p    = rocks(size=0.075, smallest=0.008, large=0.35, amount=1, patchy=0.2, chunky=0.65, rough=0.35, rounding=0.35, seed=13)
r, f = tile_random(p.id, seed=14).value, tile_random(p.face, seed=15).value
d    = fine_detail(id=p.id, size=0.015, specks=0.4, pits=0.2, seed=16)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=17)
col  = ramp(r, [(0.0, "#b58b4a"), (0.33, "#c79f5f"), (0.67, "#a1783a"), (1.0, "#d8b67d")]) * (0.6 + 0.65 * d.tone + 0.15 * f)
col  = mix(mix(col, "#d8b67d", soft.smoothstep(0.45, 0.75) * dust), "#a1783a" * 0.75, p.ground)
material(relief=0.0338, tile_size=0.6, base=surface(albedo=col, roughness=(0.62 + 0.1 * d.tone).clamp(), height=p.height + 0.01 * d.height))
