# Nut brittle, 20 cm across: whole nuts set in amber caramel
glaze = 0.6        # thickness of the caramel
p    = rocks(size=0.09, smallest=0.04, large=0.5, amount=0.7, chunky=0.85, rough=0.05, rounding=1, seed=1)
r    = tile_random(p.id, seed=2).value
soft = fbm(freq=9, octaves=5, gain=0.5, seed=3)
line = aniso_noise(scale=(40, 14), octaves=5, gain=0.7, seed=4)
lev  = 0.2 + 0.35 * glaze + 0.12 * soft
sunk = (lev - p.height).smoothstep(-0.03, 0.03)
nut  = mix("#8a5a33", "#d1a87a", 0.5 * r + 0.5 * line)
col  = mix(nut, mix("#8a4a14", "#c77f2c", soft), sunk * 0.9 + 0.1)
bub  = scatter(count=350, size=0.004, scale=(0.3, 1), softness=1, seed=5)
material(relief=0.03, tile_size=0.2, base=surface(albedo=mix(col, "#e3b06a", bub * sunk * 0.4), roughness=0.08 + 0.12 * line, height=max(p.height, lev)))
