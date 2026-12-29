# English bond brickwork, 90 cm across: courses of brick ends between courses of long bricks, red hand-moulded clay in pale lime
grime = 0.5        # soot and weather on the wall
shades = 0.6       # how much the bricks differ in tone
@pixel(units=16, out="id")
def lay(x, y):
    j = floor(y / 1.33333)

    if j % 2 == 0:
        return 1 + 40 * j + floor(x / 4)
    return 1 + 40 * j + floor((x + 1) / 2) % 8
w    = lay()
b    = bricks(id=w, size=0.08333, joint=0.0055, variety=0.6, chips=0.3, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, creased=0.6, worn=0.15, seed=111)
own  = tile_random(b.piece, seed=112)
clay = ramp(own, [(0, "#67382d"), (0.25, "#804839"), (0.5, "#8d5443"), (0.75, "#9b6553"), (1, "#764d42")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = clay * (1 + shades * 0.7 * (tile_random(b.piece, seed=113).value - 0.5))
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#b9ab96" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=116).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.08333, tile_size=0.9, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height))
