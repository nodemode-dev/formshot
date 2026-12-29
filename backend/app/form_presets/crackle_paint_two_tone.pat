# Two-tone crackle finish, 40 cm across: duck-egg paint split into islands over gold, bigger where it lay thick
gapw = 0.5         # width of the splits
a    = fractures(mode="network", scale=13, width=0.009, width_var=0.6, wiggle=0.35, branches=0.8, reach=0.07, rough=0.3, seed=1)
b    = fractures(mode="network", scale=30, width=0.004, width_var=0.6, wiggle=0.35, branches=0.6, reach=0.03, rough=0.3, seed=2)
soft = fbm(freq=4, octaves=5, gain=0.55, seed=3)
open_ = max(a.depth.smoothstep(0.55 - 0.45 * gapw, 0.6 - 0.45 * gapw), b.depth.smoothstep(0.7 - 0.4 * gapw, 0.8 - 0.4 * gapw) * soft.smoothstep(0.42, 0.55))
brush = aniso_noise(scale=(8, 200), octaves=4, gain=0.7, seed=4)
r    = tile_random(a.id, seed=5).value
lip  = (0.012 - a.dist).smoothstep(0, 0.012) * (1 - open_)
gold = mix("#c0923f", "#ecca7c", brush)
paint = mix("#8fb3ae", "#b9d3cc", 0.4 * brush + 0.3 * r + 0.3 * soft)
g    = open_.threshold(0.5)
material(relief=0.004, tile_size=0.4, base=surface(albedo=mix(paint, gold, g), metallic=g, roughness=mix(0.55 + 0.1 * brush, 0.3 + 0.12 * brush, g), height=0.7 + 0.16 * lip + 0.06 * brush - 0.55 * open_))
