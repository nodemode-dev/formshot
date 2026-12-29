# Railway ballast, 1.2 m across: heavy angular granite, brown with brake dust and iron, pale where it broke fresh
rusty = 0.45       # brake dust
p    = rocks(size=0.075, smallest=0.01, large=0.55, amount=1, patchy=0.2, chunky=0.7, rough=0.4, rounding=0, seed=1)
r, f = tile_random(p.id, seed=2).value, tile_random(p.face, seed=3).value
d    = fine_detail(id=p.id, size=0.02, specks=0.6, pits=0.2, seed=4)
soft = fbm(freq=6, octaves=7, gain=0.65, seed=5)
stone = ramp(r, [(0, "#77757a"), (0.35, "#8f8d8c"), (0.6, "#a49c98"), (0.85, "#66656a")]) * (0.5 + 0.7 * d.tone + 0.25 * f)
dust = (0.6 * soft + 0.4 * r - 0.62 + 0.5 * rusty).smoothstep(0, 0.25) * (0.5 + 0.5 * p.height)
col  = mix(stone, "#6b452e", dust * 0.55) * 1.1
material(relief=0.055, tile_size=1.2, base=surface(albedo=mix(col, "#4b4037", p.ground), roughness=0.9, height=p.height + 0.008 * d.height))
