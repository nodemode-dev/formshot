# Roman brick and rubble bands, 1.8 m across: opus mixtum, bonding courses of thin red tile running through a core of grey rubble stones in pink mortar
grime = 0.4        # weather
mortar = 0.5       # how full the joints are
@pixel(units=18, out="id band")
def lay(x, y):
    v = y % 9
    c = floor(y / 9)
    if v < 2.7:
        j = floor(v / 0.9)
        return 1 + 60 * c + 20 * j + floor((x + 1.5 * (j % 2) + 4 * rnd(c, j, 3)) / 3) % 6, 1
    d, who = cells(x, y, 1.6, 21)
    if min(v - 2.7, 9 - v) < 0.12:
        return 0, 0
    return 200 + floor(who * 5000), 0
w    = lay()
s    = stone_faces(id=w.id, size=0.05, joint=0.013, proud=0.45, broken=0.5 , ragged=0.8, pitted=0.4, layered=0.1, worn=0.2, seed=431)
j    = fill_joints(s.height, id=s.id, size=0.05, fill=mortar, smear=0.5, seed=432)
d    = fine_detail(id=s.piece, size=0.03, specks=0.4, pits=0.4, seed=433)
own  = tile_random(s.piece, seed=434).value
rock = mix(ramp(own, [(0, "#77736a"), (0.4, "#8f897c"), (0.7, "#a49a86"), (1, "#6d6a66")]), ramp(own, [(0, "#93452f"), (0.5, "#ab5a3d"), (1, "#b97452")]), w.band) * (0.5 + 0.5 * s.tone + 0.5 * d.tone)
bed  = mix("#b39a86", "#c9b39d", d.tint) * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=436).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)
material(relief=0.05, tile_size=1.8, base=surface(albedo=wall, roughness=mix(0.94, 0.86, j.stone), height=j.height))
