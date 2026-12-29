# Pistachio crumb, 10 cm across: chopped green nuts, packed loose
clumps = 0.4       # clumping
p    = rocks(size=0.05, smallest=0.01, large=0.5, amount=1, patchy=0.2, chunky=0.7, rough=0.6, rounding=0.4, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
d    = fine_detail(id=p.id, size=0.02, specks=0.3, pits=0.1, seed=4)
hill = fbm(freq=5, octaves=5, gain=0.5, seed=5)
col  = mix("#7f8a3f", "#b5bd74", (0.45 * r + 0.3 * f + 0.3 * d.tone).clamp())
col  = mix(col, "#6b3a3a", (r - 0.86).smoothstep(0, 0.02) * 0.7)
material(relief=0.063, tile_size=0.1, base=surface(albedo=col, roughness=0.6 + 0.2 * f, height=0.7 * p.height + clumps * 0.6 * hill))
