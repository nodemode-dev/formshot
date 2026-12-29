# Flaking wall, many coats, 1 m across: stairwell where thick coats of green, cream, ochre and blue paint break off in curling scabs down to grey plaster
flaked = 0.5       # how much has come off
curl = 0.6         # how far the flakes lift
fail = fbm(freq=4, octaves=6, gain=0.6, seed=1271)
p1   = peel_off(density=fail, amount=0.75 * flaked + 0.1, size=0.06, rough=0.45, curl=curl, seed=1272)
p2   = peel_off(density=fail, amount=0.55 * flaked + 0.05, size=0.06, rough=0.45, curl=curl, seed=1272)
p3   = peel_off(density=fail, amount=0.32 * flaked + 0.02, size=0.06, rough=0.55, curl=curl, seed=1272)
d    = fine_detail(size=0.03, specks=0.35, pits=0.3, cracks=0.3, seed=1273)
crk  = fractures(mode="network", scale=18, width=0.0012, branches=0.5, seed=1274).depth * fail.smoothstep(0.4, 0.55)
soft = fbm(freq=6, octaves=8, gain=0.66, seed=1275)
wall = mix("#58786a", "#749383", soft)
wall = mix(wall, mix("#cfc09a", "#e0d4b4", soft), p1.gone)
wall = mix(wall, mix("#b07f3e", "#c4965a", soft), p2.gone)
wall = mix(wall, mix("#8d877c", "#aca598", d.tint), p3.gone)
wall = mix(wall, "#ece5d2", 0.55 * max(p1.edge, max(p2.edge, p3.edge))) * (0.6 + 0.8 * d.tone)
wall = mix(wall, "#2f3a33", 0.6 * crk * (1 - p1.gone))
material(relief=0.006, tile_size=1, base=surface(albedo=wall, roughness=mix(0.45, 0.93, p1.gone), height=0.33 * p1.height + 0.33 * p2.height + 0.33 * p3.height + 0.08 * d.height - 0.1 * crk))
