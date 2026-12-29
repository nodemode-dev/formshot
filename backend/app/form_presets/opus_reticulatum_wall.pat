# Opus reticulatum, 1.1 m across: Roman net work, small tufa pyramids set cornerwise in a tight diagonal net, sunk pale joints
mortar = 0.4       # how full the joints are
grime = 0.45       # dirt and weather
@pixel(units=12, out="id")
def lay(x, y):
    i, j = floor(x + y), floor(x - y + 12)
    return 1 + (i % 12) + 40 * (j % 12) + 1000 * (floor((i + j) / 12) % 2)
w    = lay()
s    = stone_faces(id=w, size=0.035, seed=611, joint=0.01, broken=0.25, proud=0.35, uneven=0.45, ragged=0.5, pitted=0.7, layered=0, worn=0.35)
j    = fill_joints(s.height, id=s.id, size=0.035, seed=612, fill=mortar, smear=0.2)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=613)
rock = palette(id=s.piece, colors=[(0, "#8f7d64"), (0.25, "#a39173"), (0.5, "#7a6b58"), (0.75, "#b5a486"), (1, "#8a6f58")], size=0.12, seed=614) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=615).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#b3a78f" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
wall = wall * mix("#ffffff", "#8f8a7c", fbm(freq=3, octaves=9, gain=0.63, seed=617).levels(0.42, 0.75) * grime)
material(relief=0.035, tile_size=1.1, base=surface(albedo=wall, roughness=mix(0.94, 0.85, j.stone), height=j.height))
