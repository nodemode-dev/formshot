# Spiral brick panels, 1.5 m across: square fields of thin bricks wound round and round to the middle, turning left and right by turns, straw to orange
grime = 0.4        # soot and weather on the wall
stand = 0.7        # how far the bricks stand out
@pixel(units=20, out="id out")
def lay(x, y):
    j = floor(y / 1)

    ci, cj = floor(x / 10), floor(y / 10)
    px, py = x - 10 * ci - 4.5, y - 10 * cj - 4.5
    if (ci + cj) % 2 == 1:
        px = 9 - 9 - px
    base = 1 + 200 * (ci + 2 * cj)
    ex, ey = x - 10 * ci, y - 10 * cj
    if ey >= 9:
        return base + 150 + floor((ex + 10 * ci) / 3.3334) % 6, 1
    if ex >= 9:
        return base + 160 + floor(ey / 3), 1
    a = max(abs(px), abs(py))
    k = floor(a + 0.5)
    if k < 1:
        return base, 0.9
    side, s = 0, 0
    if py < -(k - 0.5) and px < k - 0.5:
        side, s = 0, px + k + 0.5
    elif px >= k - 0.5 and py < k - 0.5:
        side, s = 1, py + k + 0.5
    elif py >= k - 0.5 and px >= -(k - 0.5):
        side, s = 2, k + 0.5 - px
    else:
        side, s = 3, k + 0.5 - py
    return base + 1 + k * 16 + side * 4 + floor(s / 3), 0.55 * (k % 2)
w    = lay()
b    = bricks(id=w.id, size=0.05, joint=0.005, variety=0.6, chips=0.3, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, worn=0.2, seed=331)
own  = tile_random(b.piece, seed=332)
clay = ramp(own, [(0, "#af7d52"), (0.25, "#c09063"), (0.5, "#9f6946"), (0.75, "#cea478"), (1, "#8c593d")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#b7a88f" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=336).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.05, tile_size=1.5, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height + 0.75 * (0.4 + 0.6 * stand) * w.out))
