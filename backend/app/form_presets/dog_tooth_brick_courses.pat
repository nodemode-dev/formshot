# Dog-tooth brick courses, 1.1 m across: bricks set cornerwise in saw-toothed rows between plain courses, deep triangular shadows
grime = 0.4        # soot and weather on the wall
stand = 0.7        # how far the bricks stand out
@pixel(units=20, out="id out")
def lay(x, y):
    x, y = (x + 1) % 20, (y + 0.7) % 20
    j = floor(y / 1.42857)

    k = j % 7
    if k == 2 or k == 4:
        u = x / 2.5 + 0.5 * (k == 4)
        i = floor(u)
        return 1 + 40 * j + i % 8, 1.5 * (1 - 2 * abs(u - i - 0.5)) - 0.4
    return 1 + 40 * j + floor((x + 2 * (j % 2)) / 4) % 5, 0.75 * (k == 3 or k == 1 or k == 5)
w    = lay()
b    = bricks(id=w.id, size=0.07143, joint=0.006, variety=0.6, chips=0.3, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, seed=271)
own  = tile_random(b.piece, seed=272)
clay = ramp(own, [(0, "#905441"), (0.333, "#a0624d"), (0.667, "#ad715a"), (1, "#814839")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#bdb09b" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=276).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.07143, tile_size=1.1, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height + 0.75 * (0.4 + 0.6 * stand) * w.out))
