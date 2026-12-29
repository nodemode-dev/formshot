# Snecked rubble wall, 1.8 m across: large and small squared stones locked together by little square snecks, grey-pink granite, Scottish house
grime = 0.4        # weather
shades = 0.5       # how much the stones differ
cut = [(0, 0, 4, 3), (4, 0, 9, 2), (9, 0, 10, 1), (10, 0, 14, 3), (14, 0, 16, 2), (9, 1, 10, 3), (4, 2, 9, 4), (14, 2, 16, 5), (0, 3, 1, 4), (1, 3, 4, 6), (9, 3, 14, 5), (0, 4, 1, 6), (4, 4, 5, 5), (5, 4, 9, 7), (4, 5, 5, 8), (9, 5, 10, 6), (10, 5, 16, 7), (0, 6, 4, 8), (9, 6, 10, 9), (5, 7, 9, 9), (10, 7, 13, 10), (13, 7, 14, 8), (14, 7, 16, 9), (0, 8, 5, 10), (13, 8, 14, 10), (5, 9, 6, 10), (6, 9, 10, 12), (14, 9, 16, 12), (0, 10, 2, 12), (2, 10, 6, 12), (10, 10, 11, 11), (11, 10, 14, 12), (10, 11, 11, 12)]
@pixel(units=16, out="id")
def lay(x, y):
    v = y * 0.75
    me = 0
    for i, (x0, y0, x1, y1) in enumerate(cut):
        if x >= x0 and x < x1 and v >= y0 and v < y1:
            me = i + 1
    return me
w    = lay()
s    = stone_faces(id=w, size=0.05, seed=732, joint=0.012, broken=0.5, ragged=0.5, proud=0.5, layered=0, worn=0.15)
j    = fill_joints(s.height, id=s.id, size=0.05, seed=733, fill=0.45, smear=0.1)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=734)
rock = palette(id=s.piece, colors=[(0, "#8b8580"), (0.25, "#a39a93"), (0.5, "#a5877c"), (0.75, "#77736f"), (1, "#b19c90")], size=0.12, seed=735) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=736).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#a89f90" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
wall = mix(wall, wall * (0.55 + 0.9 * tile_random(s.piece, seed=736).value), shades * j.stone)
wall = wall * mix("#ffffff", "#8f8a7c", fbm(freq=3, octaves=9, gain=0.63, seed=737).levels(0.42, 0.75) * grime)
material(relief=0.05, tile_size=1.8, base=surface(albedo=wall, roughness=mix(0.94, 0.85, j.stone), height=j.height))
