# Corbelled brick, 1.2 m across: stepped brackets of brick that grow wider and further out course by course under a heavy band, dark plum brick
grime = 0.4        # soot and weather on the wall
stand = 0.7        # how far the bricks stand out
@pixel(units=24, out="id out")
def lay(x, y):
    j = floor(y / 1.5)

    k = j % 8
    u = x + 6 * (floor(j / 8) % 2)
    c = (u % 12) - 6
    half = 5 - k + 0.0
    if k < 2:
        return 1 + 40 * j + floor((x + 2 * (j % 2)) / 4) % 6, 2.6 - 0.3 * k
    n = floor((abs(c)) / 2 + 0.0)
    i = floor(u / 2)
    out = max(0, 6 - k) * 0.42 * (abs(c) < 7 - k)
    if out > 0:
        return 1 + 40 * j + i % 12, out
    return 1 + 40 * j + i % 12, 0
w    = lay()
b    = bricks(id=w.id, size=0.0625, joint=0.006, variety=0.6, chips=0.35, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, seed=311)
own  = tile_random(b.piece, seed=312)
clay = ramp(own, [(0, "#704c43"), (0.333, "#805a4d"), (0.667, "#8e6758"), (1, "#66463e")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#9a8f7e" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=316).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.0625, tile_size=1.2, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height + 0.75 * (0.4 + 0.6 * stand) * w.out))
