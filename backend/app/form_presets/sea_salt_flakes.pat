# Salt flakes, 10 cm across: white crystals heaped loose
clumps = 0.4       # clumping
p    = rocks(size=0.03, smallest=0.006, large=0.5, amount=1, patchy=0.2, chunky=0.7, rough=0.15, rounding=0.1, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
d    = fine_detail(id=p.id, size=0.02, specks=0.3, pits=0.1, seed=4)
hill = fbm(freq=5, octaves=5, gain=0.5, seed=5)
col  = mix("#cfd0cf", "#ecedec", (0.45 * r + 0.3 * f + 0.3 * d.tone).clamp())
col  = mix(col, "#ecedec", hill.smoothstep(0.5, 0.8) * 0.4)
material(relief=0.041, tile_size=0.1, base=surface(albedo=col, roughness=0.25 + 0.2 * f, height=0.7 * p.height + clumps * 0.6 * hill))
