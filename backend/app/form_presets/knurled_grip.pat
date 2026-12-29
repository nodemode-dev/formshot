# Diamond knurling, 6 cm across: sharp pyramids rolled into blued steel, tips worn bright, oil in the grooves
worn = 0.5         # bright wear on the tips
a    = waves(shape="triangle", freq=(30, 30))
b    = waves(shape="triangle", freq=(30, -30))
tip  = min(a, b)
r    = fbm(freq=5, octaves=6, gain=0.62, seed=1)
d    = fine_detail(size=0.01, specks=0.2, pits=0.15, seed=2)
rub  = tip.smoothstep(0.72, 0.95) * (r - 0.6 + 0.6 * worn).smoothstep(0, 0.25)
steel = mix("#7c848f", "#8f959d", d.tone)
material(relief=0.013, tile_size=0.06, base=surface(albedo=mix(steel, "#cfd1d2", rub), metallic=1, roughness=0.34 + 0.16 * d.tone - 0.14 * rub + 0.12 * (1 - tip), height=tip.smoothstep(0.05, 0.98)))
