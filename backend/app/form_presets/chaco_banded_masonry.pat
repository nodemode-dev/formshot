# Chaco banded masonry, 1.6 m across: ancestral pueblo wall, bands of finger-thin sandstone slips between rows of larger blocks, fitted tight
grime = 0.3        # dust and varnish
shades = 0.5       # how much the stones differ
rows = [(0, 1.5, 6), (1.5, 1.95, 13), (1.95, 2.3, 11), (2.3, 2.75, 14), (2.75, 3.1, 12), (3.1, 3.5, 13), (3.5, 4.8, 7), (4.8, 5.2, 12), (5.2, 5.55, 14), (5.55, 6.0, 11), (6.0, 6.35, 13), (6.35, 6.7, 12), (6.7, 8.1, 5), (8.1, 8.5, 13), (8.5, 8.85, 11), (8.85, 9.25, 14), (9.25, 9.65, 12), (9.65, 10, 13)]
@pixel(units=10, out="id")
def lay(x, y):
    me = 0
    v = y + 0.05 * fbm(x, y, 3, 1.5, 9, 3)
    v = v % 10
    for i, (a, b, n) in enumerate(rows):
        if v >= a and v < b:
            u = (x / 10 + 0.37 * i) * n
            k = floor(u)
            e = u - k - 0.35 * (rnd(k % n, i, 3) - 0.5)
            k = k - (e < 0) 
            me = 1 + 20 * i + k % n
    return me
w    = lay()
s    = stone_faces(id=w, size=0.024, seed=782, joint=0.005, broken=0.35, ragged=0.6, proud=0.5, uneven=0.6, layered=0.6, worn=0.1)
j    = fill_joints(s.height, id=s.id, size=0.024, seed=783, fill=0.2, smear=0.05)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=784)
rock = palette(id=s.piece, colors=[(0, "#b08a5c"), (0.25, "#c39d6c"), (0.5, "#9b754c"), (0.75, "#a86f4c"), (1, "#cbb084")], size=0.12, seed=785) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=786).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#8f7350" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
wall = mix(wall, wall * (0.5 + tile_random(s.piece, seed=786).value), shades * j.stone)
wall = wall * mix("#ffffff", "#8d7a66", fbm(freq=3, octaves=9, gain=0.63, seed=787).levels(0.42, 0.75) * grime)
material(relief=0.024, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.94, 0.85, j.stone), height=j.height))
