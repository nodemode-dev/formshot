# Slate chippings, 80 cm across: flat blue-grey chips lying loose, dry and dusty
dust  = 0.35       # pale dust
p    = broken_plates(size=0.12, smallest=0.012, stretch=2, angle=0, stray=1, tilt=0.8, amount=0.95, small=0.7, patchy=0.2, ragged=0.5, worn=0.2, seed=1)
r    = tile_random(p.id, seed=2).value
d    = fine_detail(id=p.id, size=0.02, specks=0.3, pits=0.2, seed=3)
soft = fbm(freq=6, octaves=7, gain=0.65, seed=4)
chip = ramp(r, [(0.0, "#4d555e"), (0.33, "#5d666f"), (0.67, "#3f464e"), (1.0, "#6f7780")]) * (0.55 + 0.9 * d.tone)
material(relief=0.04, tile_size=0.8, base=surface(albedo=mix(chip, "#a39f96", soft.smoothstep(0.4, 0.7) * dust), roughness=0.62 + 0.12 * d.tone, height=p.height + 0.01 * d.height))
