# Polychrome Victorian brick, 1.5 m across: red facing brick with a black zigzag and cream bands, tight dark joints
grime = 0.5        # soot and weather on the wall
shades = 0.6       # how much the bricks differ in tone
@pixel(units=24, out="id tone")
def lay(x, y):
    j = floor(y / 1.5)

    i = floor((x + j % 2) / 2)
    c = 2 * i + 1 - j % 2
    if j > 2 and j < 12:
        g = abs((c + 24) % 12 - 6)
        return 1 + 40 * j + i % 12, max(abs(g - (j - 3)) < 0.6, abs(g - (j - 5)) < 0.6)
    s = floor((x + 2 * (j % 2)) / 4) % 6
    return 1 + 40 * j + s, 2 * max(j == 1, j == 13)
w    = lay()
b    = bricks(id=w.id, size=0.0625, joint=0.004, variety=0.35, chips=0.12, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, seed=251)
own  = tile_random(b.piece, seed=252)
clay = ramp(own, [(0, "#814033"), (0.333, "#8e4a3d"), (0.667, "#985545"), (1, "#7a3c32")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#2f2d31", (w.tone == 1).clamp()), "#cdb98f", (w.tone == 2).clamp())
clay = clay * (1 + shades * 0.7 * (tile_random(b.piece, seed=253).value - 0.5))
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#6d655d" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=256).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.0625, tile_size=1.5, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height))
