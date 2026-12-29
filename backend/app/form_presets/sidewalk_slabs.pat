# Poured sidewalk, 3 m across: broom-finished squares with smooth tooled margins, hairline cracks, leaf stains, gum spots
stain = 0.4        # leaf and drip stains
t    = tiles(count=(2, 2), gap=0.003, bevel=0.004, height_var=0.05, seed=1)
r    = tile_random(t.id, seed=2).value
rim  = min(min(t.uv.x, 1 - t.uv.x), min(t.uv.y, 1 - t.uv.y))
marg = rim.smoothstep(0.05, 0.045)
broom = aniso_noise(scale=(8, 420), octaves=4, gain=0.8, seed=3) * (1 - marg)
crk  = crack_line(count=(2, 2), start=(0.1, 0.2), end=(0.9, 0.7), chance=0.5, width=0.0022, wiggle=0.6, branches=3, seed=4).depth
soft = fbm(freq=4, octaves=9, gain=0.68, seed=5)
leaf = scatter(count=int(60 * stain), shape="leaf", size=0.022, scale=(0.5, 1), aspect=0.6, profile="flat", seed=6)
gum  = scatter(count=34, size=0.005, scale=(0.5, 1), profile="flat", rough=0.9, seed=7)
d    = fine_detail(id=t.id, size=0.015, specks=0.45, pits=0.35, seed=8)
grey = mix("#96938b", "#bab6ac", 0.4 * soft + 0.25 * r + 0.35 * d.tone) * (0.9 + 0.14 * broom)
col  = mix(mix(grey, "#6b5c49", leaf.height.smoothstep(0.1, 0.4) * 0.4), "#55524e", gum.height.smoothstep(0.1, 0.4) * 0.75)
col  = mix(col, "#3f3b35", max(crk.smoothstep(0.2, 0.6), 1 - t.height.smoothstep(0.1, 0.5)) * 0.8)
material(relief=0.005, tile_size=3.0, base=surface(albedo=col, roughness=0.9, height=0.75 * t.height + 0.12 * broom - 0.35 * crk + 0.07 * d.height))
