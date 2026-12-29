# Random rubble in lime, 2 m across: field stones of all shapes swimming in thick white lime, only their middles look out, farmhouse wall
lime = 0.7         # how deep the stones lie in lime
grime = 0.35       # weather
m    = masonry(style="rubble", count=(8, 10), length_var=0.8, seed=671)
s    = stone_faces(id=m.id, size=0.05, seed=672, joint=0.02, broken=0.4, ragged=0.8, worn=0.5, proud=0.4)
j    = fill_joints(s.height, id=s.id, size=0.05, seed=673, fill=0.35 + 0.5 * lime, smear=1, film=0.9)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=674)
rock = palette(id=s.piece, colors=[(0, "#7b746a"), (0.25, "#8f7d67"), (0.5, "#6a6864"), (0.75, "#a08f78"), (1, "#7a5a4a")], size=0.12, seed=675) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=676).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = mix("#cfc7b6", "#e3dccc", fbm(freq=9, octaves=6, seed=679)) * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
wall = wall * mix("#ffffff", "#b3ab98", fbm(freq=3, octaves=9, gain=0.63, seed=677).levels(0.42, 0.75) * grime)
material(relief=0.05, tile_size=2, base=surface(albedo=wall, roughness=mix(0.94, 0.85, j.stone), height=j.height))
