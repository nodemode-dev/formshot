# Roughcast render, 80 cm across: wet mortar thrown at the wall, lumps and grit, whitewashed, soot in the hollows
soot = 0.4         # dirt in the hollows
a    = scatter(count=900, size=0.02, scale=(0.3, 1), softness=1, rough=0.9, evenness=0.3, seed=1)
b    = scatter(count=3500, size=0.007, scale=(0.3, 1), softness=1, rough=0.8, seed=2)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=3)
fine = fbm(freq=110, octaves=5, gain=0.9, seed=4)
h    = 0.45 * a.height + 0.3 * b.height + 0.25 * soft + 0.08 * fine
hol  = cavity(h, radius=0.012, strength=7)
d    = fine_detail(size=0.02, specks=0.3, pits=0.3, seed=5)
white = mix("#cfcabd", "#ece7da", d.tone)
material(relief=0.026, tile_size=0.8, base=surface(albedo=mix("#7d776b", white, (hol + 0.5 * (1 - soot)).clamp()) * (0.85 + 0.2 * soft), roughness=0.93, height=h))
