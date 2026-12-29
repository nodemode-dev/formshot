# Diaper brickwork, 1.12 m across: Tudor red wall of thin bricks with a net of lozenges drawn in burnt black brick ends
grime = 0.5        # soot and weather on the wall
shades = 0.6       # how much the bricks differ in tone
@pixel(units=20, out="id dark")
def lay(x, y):
    j = floor(y / 1)

    i = floor((x + j % 2) / 2)
    c = 2 * i + 1 - j % 2
    k = i + 1 - 2 * ((i + floor(j / 2)) % 2)
    d = 2 * k + 1 - j % 2
    a = max((c - j - 1 + 100) % 10 < 0.5, (c + j - 1 + 100) % 10 < 0.5)
    b = max((d - j - 1 + 100) % 10 < 0.5, (d + j - 1 + 100) % 10 < 0.5)
    if a or b:
        return 1 + 20 * j + (i + 10) % 10, a
    return 1 + 20 * j + (min(i, k) + 10) % 10, 0
w    = lay()
b    = bricks(id=w.id, size=0.05, joint=0.006, variety=0.6, chips=0.3, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, creased=0.5, seed=231)
own  = tile_random(b.piece, seed=232)
clay = ramp(own, [(0, "#854b3b"), (0.333, "#935744"), (0.667, "#9e6451"), (1, "#7b4437")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(clay, "#34333a", 0.92 * w.dark)
clay = clay * (1 + shades * 0.7 * (tile_random(b.piece, seed=233).value - 0.5))
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#bcae97" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=236).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.05, tile_size=1.12, base=surface(albedo=wall, roughness=mix(0.92, 0.84 - 0.35 * w.dark, b.brick), height=b.height))
