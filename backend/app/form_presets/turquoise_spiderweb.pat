# Spiderweb turquoise, 8 cm across: robin-egg blue nuggets of turquoise held in a fine dark brown web, some greener, some paler

web = 0.5          # thickness of the web
a = worley(scale=8, bend=0.55, seed=3141)
b = worley(scale=19, bend=0.5, seed=3142)
where = fbm(freq=3, octaves=4, seed=3143)
rough_ = fbm(freq=20, octaves=6, gain=0.68, seed=3144)
wide = (0.02 + 0.17 * web) * rough_ * 1.9
la = (wide - a.border).smoothstep(0, 0.02)
lb = (wide * 1.5 * where.smoothstep(0.4, 0.6) - b.border).smoothstep(0, 0.035)
line = max(la, lb)
own, two = tile_random(a.id, seed=3145).value, tile_random(b.id, seed=3146).value
d = fine_detail(size=0.015, specks=0.25, pits=0.06, seed=3147)
stone = ramp(0.45 * own + 0.25 * two + 0.35 * where, [(0.15, "#2f97a5"), (0.38, "#4fb5bd"), (0.58, "#74c9c6"), (0.78, "#8fcfb4"), (0.95, "#b2e0d6")])
stone = mix(stone, "#8a6a43", 0.35 * (wide * 1.8 - a.border).smoothstep(0, 0.06))
stone = mix(stone, mix("#2c211c", "#6d4a2e", rough_), 0.95 * line) * (0.8 + 0.4 * d.tone)
puff = a.border.smoothstep(0, 0.3)
material(relief=0.006, tile_size=0.08, base=surface(albedo=stone, roughness=0.2 + 0.1 * d.tone + 0.2 * line, height=0.4 + 0.3 * puff - 0.25 * line + 0.08 * d.height))
