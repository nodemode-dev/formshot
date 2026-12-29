# Brown sugar, 10 cm across: damp golden crystals in soft clumps
clumps = 0.4       # clumping
p    = rocks(size=0.016, smallest=0.0032, large=0.5, amount=1, patchy=0.2, chunky=0.7, rough=0.6, rounding=0.4, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
d    = fine_detail(id=p.id, size=0.02, specks=0.3, pits=0.1, seed=4)
hill = fbm(freq=5, octaves=5, gain=0.5, seed=5)
col  = mix("#8f5f2e", "#c69556", (0.45 * r + 0.3 * f + 0.3 * d.tone).clamp())
col  = mix(col, "#c69556", hill.smoothstep(0.5, 0.8) * 0.4)
material(relief=0.0256, tile_size=0.1, base=surface(albedo=col, roughness=0.6 + 0.2 * f, height=0.7 * p.height + clumps * 0.6 * hill))
