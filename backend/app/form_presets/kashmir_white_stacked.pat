# Kashmir white granite, 1.5 m across: stacked in straight rows, pale grain with garnet dots, left rough
veins = 0.7        # strength of the specks
gloss = 0.2       # polish of the surface
t    = tiles(count=(3, 9), row_offset=0, gap=0.0032, bevel=0.0032, height_var=0.08, wear=0.3, seed=1)
d    = fine_detail(id=t.id, size=0.02, specks=0.4, pits=0.3, seed=7)
g1   = worley(scale=80, bend=0.6, seed=23)
g2   = worley(scale=140, bend=0.6, seed=24)
line = max((0.07 - tile_random(g1.id, seed=25).value).smoothstep(0, 0.01), 0.5 * tile_random(g2.id, seed=26).value.smoothstep(0.55, 1))
stone = palette(id=t.id, colors=[(0.0, "#cfcac0"), (0.33, "#dedad1"), (0.67, "#bdb6aa"), (1.0, "#e8e4dc")], size=0.16, speckle=0.3, seed=9) * (0.55 + 0.9 * d.tone)
stone = mix(stone, "#6b3f3a", (line * veins * 1.6).clamp())
r    = tile_random(t.id, seed=2).value
joint = mix("#6e675d", "#b8b0a3", d.tint)
face = t.height.smoothstep(0.08, 0.5)
material(relief=0.014, tile_size=1.5, base=surface(albedo=mix(joint, stone * (0.9 + 0.2 * r), face), roughness=mix(0.9, ((1.02 - gloss) * 0.9 + 0.1 * d.tone).clamp(), face), height=0.75 * t.height + 0.08 * r * face + (0.12 * d.height + 0.6 * fbm(freq=9, octaves=8, gain=0.62, mode="ridged", seed=29)) * face * 0.6))
