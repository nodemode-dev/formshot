# Cobbles laced with brick, 1.5 m across: round beach cobbles in rows between double courses of red brick, coastal cottage
grime = 0.35       # weather
wet = 0.3          # shine on the cobbles
@pixel(units=18, out="id band")
def lay(x, y):
    x, y = (x + 1) % 18, (y + 5.2) % 18
    v = y % 9
    c = floor(y / 9)
    if v < 2.6:
        j = floor(v / 1.3)
        return 1 + 60 * c + 20 * j + floor(((x + 1.5 * (j % 2)) % 18) / 3), 1
    j = floor((v - 2.6) / 1.6)
    n = 11
    u = (x / 18 * n + 0.5 * (j % 2) + 0.3 * noise(x, y, 6, 30, j + 5)) % n
    i = floor(u)
    r = hypot((u - i - 0.5) * 1.15, ((v - 2.6) / 1.6 - j - 0.5) * 1.05)
    return (r < 0.44 + 0.08 * (rnd(i, j, c + 8) - 0.5)) * (300 + 80 * c + 14 * j + i), 0
w    = lay()
s    = stone_faces(id=w.id, size=0.042, seed=742, joint=0.004, broken=0.12, ragged=0.35, proud=0.7, worn=0.8, layered=0, pitted=0.15, rough=0.25)
j    = fill_joints(s.height, id=s.id, size=0.042, seed=743, fill=0.35, smear=0.2)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=744)
rock = palette(id=s.piece, colors=[(0, "#77757a"), (0.25, "#96918a"), (0.5, "#5f6066"), (0.75, "#a89b88"), (1, "#847468")], size=0.12, seed=745) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=746).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#c0b39c" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
clay = mix("#8a4735", "#ab6a50", tile_random(s.piece, seed=746).value) * (0.4 + 1.1 * d.tone)
wall = mix(wall, clay, w.band * j.stone)
wall = wall * mix("#ffffff", "#8f8a7c", fbm(freq=3, octaves=9, gain=0.63, seed=747).levels(0.42, 0.75) * grime)
material(relief=0.042, tile_size=1.5, base=surface(albedo=wall, roughness=mix(0.94, 0.75 - 0.4 * wet * (1 - w.band), j.stone), height=j.height))
