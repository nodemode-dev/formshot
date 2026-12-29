# Inca polygonal wall, 3 m across: giant many-cornered stones cut to fit without mortar, pillowed faces and knife-thin joints, dark andesite
pillow = 0.6       # how far the faces swell
grime = 0.4        # lichen and weather
@pixel(units=6, out="id edge")
def lay(x, y):
    d, who = cells(x, y, 1.5, 14)
    d2, sub = cells(x, y, 0.75, 27)
    if who > 0.72:
        return 4000 + floor(sub * 9999) + 10000 * (who > 0.86), min(d, d2)
    return 1 + floor(who * 3999), d
w    = lay()
s    = stone_faces(id=w.id, size=0.05, seed=631, joint=0.002, proud=0.3, uneven=0.12, broken=0.05, ragged=0.05, layered=0, pitted=0.3, rough=0.25, cracks=0.1, worn=0.3)
j    = fill_joints(s.height, id=s.id, size=0.05, seed=632, fill=0.05, smear=0)
d    = fine_detail(id=s.piece, size=0.03, specks=0.45, pits=0.35, seed=633)
rock = palette(id=s.piece, colors=[(0, "#87857e"), (0.333, "#96938a"), (0.667, "#75746f"), (1, "#a39d8f")], size=0.12, seed=634) * (0.5 + 0.6 * s.tone + 0.4 * d.tone) * (0.85 + 0.3 * tile_random(s.piece, seed=635).value)
rock = mix(rock, "#2c2824", 0.5 * s.holes)
bed  = "#3a3631" * (0.5 + j.tone)
wall = mix(bed, mix(rock, bed, 0.5 * j.film), j.stone)
wall = wall * mix("#ffffff", "#a5a294", fbm(freq=3, octaves=9, gain=0.63, seed=637).levels(0.42, 0.75) * grime)
belly = w.edge.smoothstep(0, 0.22).pow(0.5)
wall = wall * (0.35 + 0.72 * belly) * (0.8 + 0.4 * tile_random(w.id, seed=638).value)
material(relief=0.05, tile_size=3, base=surface(albedo=wall, roughness=0.8, height=j.height + 1.1 * pillow * belly))
