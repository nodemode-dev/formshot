# Garden soil, 1 m across: fine crumbs and small clods
damp  = 0.4        # dark and damp
p    = rocks(size=0.045, smallest=0.004, large=0.1, amount=0.95, chunky=0.75, rough=0.8, rounding=0.5, seed=1)
r    = tile_random(p.id, seed=2).value
d    = fine_detail(size=0.02, specks=0.35, pits=0.5, seed=4)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=5)
col  = ramp((0.5 * r + 0.5 * soft), [(0.0, "#33271f"), (0.33, "#41332a"), (0.67, "#271d17"), (1.0, "#504036")]) * (0.5 + d.tone) * (1.2 - 0.5 * damp)
material(relief=0.035, tile_size=1, base=surface(albedo=col, roughness=0.93, height=0.75 * p.height + 0.25 * soft + 0.03 * d.height))
