# Dentil brick courses, 1 m across: brick ends stepping out like teeth under projecting string courses, brown and buff brick
grime = 0.4        # soot and weather on the wall
stand = 0.7        # how far the bricks stand out
@pixel(units=18, out="id out")
def lay(x, y):
    j = floor(y / 1.5)

    k = j % 6
    if k == 1 or k == 2:
        i = floor(x / 1.5)
        return 1 + 40 * floor(j / 6) + i + 20 * 0, 1.1 * (i % 2)
    if k == 0:
        return 200 + 40 * j + floor((x + 1) / 2) % 9, 1.6
    return 200 + 40 * j + floor((x + 1.5 * (j % 2)) / 3.6) % 5, 0.55 * (k == 3)
w    = lay()
b    = bricks(id=w.id, size=0.08333, joint=0.006, variety=0.6, chips=0.3, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, torn=0.4, seed=291)
own  = tile_random(b.piece, seed=292)
clay = ramp(own, [(0, "#84674f"), (0.333, "#97795c"), (0.667, "#ab8c6c"), (1, "#755845")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#a89b86" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=296).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.08333, tile_size=1, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height + 0.75 * (0.4 + 0.6 * stand) * w.out))
