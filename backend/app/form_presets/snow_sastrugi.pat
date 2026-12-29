# Sastrugi, 4 m across: hard polar snow cut by the wind into overhanging tongues and stepped prows, all pointing one way
wind = 0.6         # depth of the carving
a    = broken_plates(size=0.32, smallest=0.05, stretch=1, angle=180, stray=0.1, tilt=1, amount=0.9, small=0.35, patchy=0.4, ragged=0.35, worn=0.55, scars=0, seed=11)
b    = broken_plates(size=0.1, smallest=0.02, stretch=1, angle=180, stray=0.12, tilt=1, amount=0.7, small=0.5, patchy=0.8, ragged=0.3, worn=0.5, scars=0, seed=12)
long_ = aniso_noise(scale=(3, 15), octaves=4, gain=0.55, seed=13)
str_ = aniso_noise(scale=(6, 90), octaves=3, gain=0.6, seed=14)
grit = fbm(freq=128, octaves=4, gain=1.0, seed=15)
h    = 0.75 * a.height + 0.25 * b.height + 0.3 * long_ + 0.03 * str_
low  = 1 - cavity(h, radius=0.015, strength=10)
col  = mix("#e2e8ec", "#f0f0ee", 0.5 * grit + 0.5 * h) * (0.95 + 0.05 * str_)
material(relief=0.075 , tile_size=4, base=surface(albedo=mix(col, "#a9c0d4", (low * 0.7 + a.lip * 0.2).clamp()), roughness=0.62 + 0.15 * grit, height=(0.4 + wind) * h + 0.012 * grit))
