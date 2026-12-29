# Coursed rubble wall, 2 m across: rough squared stones in rows of uneven height, honey and grey ironstone, wide sandy joints
mortar = 0.45      # how full the joints are
grime = 0.4        # weather
m    = ashlar(count=(6, 9), course_var=0.45, length_var=0.6, gap=0, bevel=0, seed=661)
s    = stone_faces(id=m.id, size=0.05, seed=662, joint=0.014, broken=0.55, ragged=0.9, pitted=0.3, layered=0.35, worn=0.2)
j    = fill_joints(s.height, id=s.id, size=0.05, seed=663, fill=mortar, smear=0.4)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=664)
rock = palette(id=s.piece, colors=[(0, "#9a7a4e"), (0.25, "#b39363"), (0.5, "#80664a"), (0.75, "#8d8574"), (1, "#a5713f")], size=0.12, seed=665) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=666).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#b9a888" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
wall = wall * mix("#ffffff", "#8f8a7c", fbm(freq=3, octaves=9, gain=0.63, seed=667).levels(0.42, 0.75) * grime)
material(relief=0.05, tile_size=2, base=surface(albedo=wall, roughness=mix(0.94, 0.85, j.stone), height=j.height))
