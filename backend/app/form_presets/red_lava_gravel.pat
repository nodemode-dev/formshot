# Red lava gravel, 80 cm across: small bubbly red lava stones
dust  = 0.3        # pale dust
p    = rocks(size=0.032, smallest=0.007, large=0.8, amount=1, patchy=0.2, chunky=0.65, rough=0.5, rounding=0.4, seed=15)
r, f = tile_random(p.id, seed=16).value, tile_random(p.face, seed=17).value
d    = fine_detail(id=p.id, size=0.015, specks=0.4, pits=0.2, seed=18)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=19)
col  = ramp(r, [(0.0, "#6e3226"), (0.33, "#84402f"), (0.67, "#58271e"), (1.0, "#9a5440")]) * (0.6 + 0.65 * d.tone + 0.15 * f)
col  = mix(mix(col, "#9a5440", soft.smoothstep(0.45, 0.75) * dust), "#58271e" * 0.75, p.ground)
material(relief=0.0375, tile_size=0.8, base=surface(albedo=col, roughness=(0.86 + 0.1 * d.tone).clamp(), height=p.height + 0.01 * d.height))
