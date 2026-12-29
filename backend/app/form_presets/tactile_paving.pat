# Tactile paving, 1.2 m across: yellow slabs with rows of flat-topped blisters, soles' grey on the domes, chewing gum
grime_ = 0.45      # street dirt
t    = tiles(count=(3, 3), gap=0.004, bevel=0.003, height_var=0.08, wear=0.3, seed=1)
r    = tile_random(t.id, seed=2).value
s    = shape(shape="disc", size=(0.5, 0.5))
dome = repeat((-s.sdf).smoothstep(0, 0.1), count=15)
d    = fine_detail(id=t.id, size=0.02, specks=0.55, pits=0.35, seed=3)
soft = fbm(freq=5, octaves=8, gain=0.67, seed=4)
gum  = scatter(count=16, size=0.012, scale=(0.5, 1), profile="flat", rough=0.9, seed=5)
face = t.height.smoothstep(0.1, 0.5)
col  = mix("#c29330", "#ddb350", 0.5 * r + 0.5 * d.tone) * (0.65 + 0.6 * d.tone)
col  = mix(col, "#5f594d", (soft.smoothstep(0.35, 0.75) * (1 - 0.5 * dome) + 0.25 * dome * soft) * grime_)
col  = mix(col, "#6f6c68", gum.height.smoothstep(0.2, 0.4) * 0.85)
material(relief=0.0065, tile_size=1.2, base=surface(albedo=mix("#4b463d", col, face), roughness=0.86 - 0.12 * dome, height=0.4 * t.height + 0.5 * dome * face + 0.06 * d.height + 0.05 * gum.height))
