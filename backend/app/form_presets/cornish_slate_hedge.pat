# Cornish slate hedge, 1.6 m across: thin slates stood on edge in leaning rows, one row left and the next one right, turf and moss in between
green = 0.5        # moss and turf
grime = 0.3        # lichen and dust
@pixel(units=10, out="id")
def lay(x, y):
    v = y / 1.6667 + 0.05 * fbm(x, y, 2.5, 2.5, 5, 3)
    j = floor(v)
    f = v - j
    s = 1 - 2 * (j % 2)
    u = (x + s * f * 0.95 + 0.08 * fbm(x, y, 0.8, 1, 8, 4)) / 0.2632
    i = floor(u)
    e = u - i - 0.5 * (rnd((i + 76) % 38, j % 6, 3) - 0.5)
    i = i - (e < 0)
    return (min(f, 1 - f) > 0.04 + 0.05 * rnd((i + 76) % 38, j % 6, 4)) * (1 + (i + 76) % 38 + 40 * ((j + 6) % 6))
w    = lay()
s    = stone_faces(id=w, size=0.04, seed=842, joint=0.004, broken=0.45, ragged=0.7, proud=0.7, uneven=0.9, layered=0.9, worn=0)
j    = fill_joints(s.height, id=s.id, size=0.04, seed=843, fill=0.3, smear=0, sandy=1)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=844)
rock = palette(id=s.piece, colors=[(0, "#565b60"), (0.25, "#6b6f72"), (0.5, "#4a4e54"), (0.75, "#7d776b"), (1, "#676058")], size=0.12, seed=845) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=846).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#5b4d3a" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
wall = wall * mix("#ffffff", "#a7a48f", fbm(freq=3, octaves=9, gain=0.63, seed=846).levels(0.42, 0.75) * grime)
grow = ((1 - cavity(j.height, radius=0.02, strength=6)) * 0.7 + fbm(freq=5, octaves=9, gain=0.68, seed=847) - 1.02 + 0.5 * green).smoothstep(0, 0.12)
fuzz = fbm(freq=110, octaves=5, gain=0.95, seed=848)
wall = mix(wall, mix("#4a5a26", "#8b9a4c", fuzz), 0.9 * grow)
material(relief=0.04, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.94, 0.85, j.stone), height=j.height + 0.12 * grow * fuzz))
