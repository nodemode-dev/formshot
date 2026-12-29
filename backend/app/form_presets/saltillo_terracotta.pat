# Sun-dried terracotta floor, 1.5 m across: thick soft-edged squares, ash blooms, a paw print's worth of dents, sandy joints
bloom = 0.4        # pale ash and lime bloom
t    = tiles(count=(5, 5), gap=0.012, bevel=0.016, height_var=0.3, size_var=0.2, corner=0.014, wear=0.7, row_jitter=0.04, seed=1)
d    = fine_detail(id=t.id, size=0.06, specks=0.4, pits=0.45, cracks=0.15, bumps=0.3, seed=2)
clay = palette(id=t.id, colors=[(0, "#a75b38"), (0.35, "#bd7448"), (0.7, "#cf9365"), (1, "#8c4a30")], size=0.22, speckle=0.3, seed=3) * (0.5 + d.tone)
ash  = fbm(freq=6, octaves=8, gain=0.68, seed=4).smoothstep(0.56 - 0.2 * bloom, 0.76) * bloom
dent = scatter(count=90, size=0.014, scale=(0.4, 1), evenness=0.1, profile="dome", rough=0.8, seed=5)
face = t.height.smoothstep(0.05, 0.3)
sand = palette(colors=[(0, "#8d8172"), (0.5, "#a69a88"), (1, "#766b5e")], size=0.03, speckle=0.5, seed=6)
material(relief=0.012, tile_size=1.5, base=surface(albedo=mix(sand, mix(clay, "#dcc6ab", ash * (0.5 + 0.5 * d.tone)) * (1 - 0.4 * d.pits), face),
    roughness=mix(0.95, 0.62 + 0.2 * ash + 0.12 * d.tone, face), height=0.75 * t.height + 0.12 * d.height - 0.08 * dent.height * face + 0.05 * fbm(freq=90, octaves=4, gain=0.8, seed=7) * (1 - face)))
