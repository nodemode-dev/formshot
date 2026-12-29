# Rat-trap bond brickwork, 90 cm across: bricks stood on edge, tall faces and narrow ends in turn with a hollow behind, salmon pink clay
grime = 0.5        # soot and weather on the wall
shades = 0.6       # how much the bricks differ in tone
@pixel(units=16, out="id rowlock")
def lay(x, y):
    j = floor(y / 2)

    u = (x + 2.666667 * (j % 2)) % 16
    k = floor(u / 5.333333)
    return 1 + 10 * j + 2 * k + (u - 5.333333 * k >= 4), (u - 5.333333 * k >= 4)
w    = lay()
b    = bricks(id=w.id, size=0.125, joint=0.008, variety=0.6, chips=0.3, pits=0.5, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, torn=0.4, seed=191)
own  = tile_random(b.piece, seed=192)
clay = ramp(own, [(0, "#a77462"), (0.333, "#b68470"), (0.667, "#9e6855"), (1, "#c39682")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = clay * (1 + shades * 0.7 * (tile_random(b.piece, seed=193).value - 0.5))
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#b8b0a2" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=196).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.125, tile_size=0.9, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height + 0.12 * w.rowlock * b.brick))
