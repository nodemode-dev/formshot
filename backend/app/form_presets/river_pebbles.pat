# River pebbles, 60 cm across: smooth stones in slate, rust, cream and green, small ones filling in, some with a white ring
wet  = 0.3         # water-darkened and glossy
p    = rocks(size=0.13, smallest=0.012, large=0.35, amount=1, patchy=0.3, chunky=0.6, rough=0.08, rounding=1, seed=1)
r, s = tile_random(p.id, seed=2).value, tile_random(p.id, seed=3).value
d    = fine_detail(id=p.id, size=0.02, specks=0.4, pits=0.12, seed=4)
stone = ramp(r, [(0, "#5e666b"), (0.2, "#8d8375"), (0.36, "#b9ab95"), (0.5, "#6d5a4c"), (0.62, "#96654c"), (0.74, "#707a6b"), (0.86, "#d3cbbd"), (0.95, "#3f4346")], interpolation="constant") * (0.6 + 0.8 * d.tone)
band = (0.12 - abs(p.uv.x + 0.3 * p.uv.y + 0.4 * (s - 0.5))).smoothstep(0, 0.03) * (0.14 - s).smoothstep(0, 0.01)
stone = mix(stone, "#e6e0d3", band * 0.85) * (1 - 0.35 * wet)
silt = mix("#4d4335", "#7a6c57", fbm(freq=100, octaves=5, gain=0.9, seed=5))
material(relief=0.075, tile_size=0.6, base=surface(albedo=mix(stone, silt, p.ground), roughness=mix(0.62 - 0.36 * wet + 0.1 * d.tone, 0.92, p.ground), height=p.height + 0.006 * d.height))
