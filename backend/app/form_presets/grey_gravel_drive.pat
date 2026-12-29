# Crushed grey gravel, 1 m across: sharp stones of one size packed by wheels, stone dust, a few brown ones
dusty = 0.45       # stone dust over everything
p    = rocks(size=0.045, smallest=0.012, large=0.5, amount=1, patchy=0.4, chunky=0.55, rough=0.5, rounding=0.1, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
d    = fine_detail(id=p.id, size=0.015, specks=0.4, pits=0.2, seed=4)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=5)
stone = ramp(r, [(0, "#6b6d6e"), (0.35, "#85878a"), (0.6, "#9da0a1"), (0.8, "#575a5c"), (0.93, "#8c7a66")], interpolation="constant") * (0.6 + 0.6 * d.tone + 0.25 * f)
dust = (p.height.smoothstep(0.7, 0.2) * 0.7 + 0.5 * soft).smoothstep(0.5, 0.9) * dusty
fines = mix("#6f6a62", "#9a948a", fbm(freq=128, octaves=4, gain=1.0, seed=6))
material(relief=0.034, tile_size=1.0, base=surface(albedo=mix(mix(stone, "#a8a196", dust), fines, p.ground), roughness=0.88, height=p.height + 0.02 * soft))
