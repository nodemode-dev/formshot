# Sandy loam, 1 m across: loose crumbs raked into soft furrows
damp  = 0.4        # dark and damp
p    = rocks(size=0.028, smallest=0.004, large=0.05, amount=0.95, chunky=0.75, rough=0.8, rounding=0.5, seed=12)
r    = tile_random(p.id, seed=13).value
d    = fine_detail(size=0.02, specks=0.35, pits=0.5, seed=15)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=16)
col  = ramp((0.5 * r + 0.5 * soft), [(0.0, "#8d6f4d"), (0.33, "#9d7f5c"), (0.67, "#7d6040"), (1.0, "#ae906c")]) * (0.5 + d.tone) * (1.2 - 0.5 * damp)
material(relief=0.035, tile_size=1, base=surface(albedo=col, roughness=0.93, height=0.45 * p.height + 0.6 * warp(waves(shape="sine", freq=(0, 6)), amount=0.03, freq=5, octaves=4, seed=19) + 0.03 * d.height))
