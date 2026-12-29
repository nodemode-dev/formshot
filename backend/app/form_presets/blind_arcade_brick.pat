# Blind arcade in brick, 1.6 m across: rows of small round arches with wedge-laid bricks, sunk panels in warm red walling
grime = 0.4        # soot and weather on the wall
stand = 0.7        # how far the bricks stand out
@pixel(units=24, out="id out")
def lay(x, y):
    j = floor(y / 1.2)

    ci = floor(x / 6)
    cj = floor(y / 12)
    px, py = x - 6 * ci - 3, y - 12 * cj - 4.8
    r = hypot(px, py)
    base = 1000 * (1 + ci + 4 * cj)
    deep = (abs(px) < 1.7 and py > 0 and py < 4.8) or (r < 1.7)
    if deep:
        return 1 + 30 * j + floor((x + 2 * (j % 2)) / 4) % 6, -1.7
    if py <= 0 and r < 2.95:
        a = atan2(-py, px) / 3.14159265
        return base + floor(a * 11), 0.45
    if py > 4.8 and py < 6.0:
        return base + 50 + floor((x + 1) / 2), 0.7
    return 1 + 30 * j + floor((x + 2 * (j % 2)) / 4) % 6 + 10, 0
w    = lay()
b    = bricks(id=w.id, size=0.05, joint=0.005, variety=0.6, chips=0.3, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, seed=371)
own  = tile_random(b.piece, seed=372)
clay = ramp(own, [(0, "#8b4c39"), (0.333, "#9a5a44"), (0.667, "#a86b53"), (1, "#7e4333")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#c1b49d" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=376).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.05, tile_size=1.6, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height + 0.75 * (0.4 + 0.6 * stand) * w.out))
