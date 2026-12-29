# Flint and stone chequer, 1.6 m across: East Anglian flushwork, squares of smooth cream limestone by turns with squares of split black flint
grime = 0.35       # soot and weather
gloss = 0.6        # glassy shine of the flint
@pixel(units=8, out="id white")
def lay(x, y):
    x, y = (x + 0.5) % 8, (y + 0.5) % 8
    i, j = floor(x), floor(y)
    if (i + j) % 2 == 0:
        return 1 + i + 8 * j, 1
    d, who = cells(x, y, 0.27, 6)
    return 100 + floor(who * 90) + 100 * (i + 8 * j), 0
w    = lay()
s    = stone_faces(id=w.id, size=0.018, seed=752, joint=0.005, broken=0.35, ragged=0.5, proud=0.4, uneven=0.3, layered=0, pitted=0, cracks=0.1)
j    = fill_joints(s.height, id=s.id, size=0.018, seed=753, fill=0.4, smear=0.1)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=754)
rock = palette(id=s.piece, colors=[(0, "#2f3136"), (0.25, "#45474c"), (0.5, "#5e5c59"), (0.75, "#3a3b40"), (1, "#827a6e")], size=0.12, seed=755) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=756).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#b5ab98" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
pale = palette(id=w.id, colors=["#cfc4ac", "#dbd2bd", "#c2b59a"], size=0.1, seed=756) * (0.55 + 0.9 * d.tone)
wall = mix(wall, pale, w.white * j.stone)
wall = wall * mix("#ffffff", "#8f8a7c", fbm(freq=3, octaves=9, gain=0.63, seed=757).levels(0.42, 0.75) * grime)
material(relief=0.018, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.93, mix(0.65 - 0.45 * gloss, 0.86, w.white), j.stone), height=mix(j.height, 0.45 + 0.12 * d.height, w.white * j.stone)))
