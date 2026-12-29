# Kashmir white granite, 1.8 m across: pale grain with garnet dots, polished
veins = 0.7        # strength of the specks
gloss = 0.9       # polish of the surface
d    = fine_detail(size=0.02, specks=0.4, pits=0.08, seed=7)
g1   = worley(scale=80, bend=0.6, seed=23)
g2   = worley(scale=140, bend=0.6, seed=24)
line = max((0.07 - tile_random(g1.id, seed=25).value).smoothstep(0, 0.01), 0.5 * tile_random(g2.id, seed=26).value.smoothstep(0.55, 1))
stone = palette(colors=[(0.0, "#cfcac0"), (0.33, "#dedad1"), (0.67, "#bdb6aa"), (1.0, "#e8e4dc")], size=0.22, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#6b3f3a", (line * veins * 1.6).clamp())
material(relief=0.0006, tile_size=1.8, base=surface(albedo=stone, roughness=((1.02 - gloss) * 0.9 + 0.07 * d.tone).clamp(), height=0.5 + 0.12 * d.height))
