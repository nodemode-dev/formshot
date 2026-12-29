# Split-face block, 1.2 m across: concrete blocks broken open along their length, craggy buff faces full of crushed stone, tight flush joints
grime = 0.35       # weather
crag = 0.6         # how rough the broken faces are
t    = tiles(count=(3, 6), row_offset=0.5, gap=0, bevel=0, seed=921)
s    = stone_faces(id=t.id, size=0.05, joint=0.01, proud=0.35, uneven=0.2, broken=0.9, rough=0.9, ragged=0.35, layered=0, pitted=0.5, cracks=0.1, seed=922)
g    = aggregate(size=0.012, smallest=0.003, amount=0.8, large=0.5, proud=0.6, seed=923)
own  = tile_random(t.id, seed=924).value
on   = (s.id == 0).smoothstep(0.6, 0.4)
chip = ramp(tile_random(g.id, seed=925).value, [(0, "#6b6258"), (0.4, "#a0927c"), (0.75, "#c9bca2"), (1, "#8d6e55")])
face = mix("#a3947b" * (0.85 + 0.3 * own), chip, 0.75 * g.stone) * (0.35 + 1.25 * s.tone)
d    = fine_detail(size=0.02, specks=0.5, pits=0.4, seed=926)
lime = mix("#8f887b", "#aaa394", d.tint) * (0.5 + d.tone)
wall = mix(lime, face, on)
wall = wall * mix("#ffffff", "#9d978a", fbm(freq=3, octaves=9, gain=0.63, seed=927).levels(0.42, 0.75) * grime)
material(relief=0.05, tile_size=1.2, base=surface(albedo=wall, roughness=0.94, height=mix(0.05 + 0.05 * d.height, 0.15 + (0.4 + 0.9 * crag) * s.height + 0.1 * g.height, on)))
