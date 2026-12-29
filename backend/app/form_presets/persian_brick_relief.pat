# Persian brick relief, 1.4 m across: hazarbaf, a thousand weavings: buff bricks in and out in nested lozenges with turquoise glazed squares between them
grime = 0.4        # soot and weather on the wall
stand = 0.7        # how far the bricks stand out
@pixel(units=24, out="id out glaze")
def lay(x, y):
    j = floor(y / 1)

    i = floor(x)
    l = abs((i % 12) - 6) + abs((j % 12) - 6)
    m = min(l, 12 - l)
    if m == 0 or m == 3:
        return 1 + i + 24 * j, 0.35, 1
    if m == 6:
        return 1 + i + 24 * j, 0.9, 0
    k = i + 1 - 2 * ((i + j) % 2)
    n = abs((k + 24) % 12 - 6) + abs((j % 12) - 6)
    n = min(n, 12 - n)
    if n == 0 or n == 3 or n == 6:
        return 1 + i + 24 * j, 0, 0
    return 600 + (min(i, k) + 24) % 24 + 24 * j, 0, 0
w    = lay()
b    = bricks(id=w.id, size=0.04167, joint=0.006, variety=0.6, chips=0.3, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, worn=0.2, seed=351)
own  = tile_random(b.piece, seed=352)
clay = ramp(own, [(0, "#b6976c"), (0.333, "#c5a77d"), (0.667, "#a6855c"), (1, "#d1b991")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(clay, mix("#1f7f86", "#4fb4b0", own) , w.glaze)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#a9987c" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=356).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.04167, tile_size=1.4, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height + 0.8 * (0.4 + 0.6 * stand) * w.out))
