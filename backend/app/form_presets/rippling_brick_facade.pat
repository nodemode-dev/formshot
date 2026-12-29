# Rippling brick facade, 2.2 m across: each brick turned a little further than its neighbour, so that light runs over the wall in slow waves, pale sand brick
turn = 0.6         # how far the bricks turn out
grime = 0.3        # weather
@pixel(units=40, out="id tilt")
def lay(x, y):
    j = floor(y / 2)
    i = floor((x + 2 * (j % 2)) / 4)
    cx, cy = 4 * i + 2 - 2 * (j % 2), 2 * j + 1
    a = sin(6.2831853 * (cx / 40 + 0.35 * sin(6.2831853 * cy / 40))) 
    return 1 + (i % 10) + 10 * j, a * (x - cx) / 2 + abs(a)
w    = lay()
b    = bricks(id=w.id, size=0.05, joint=0.0035, variety=0.35, chips=0.12, pits=0.2, recess=0.8, hollow=0.35, smear=0.08, aged=0.25, seed=581)
own  = tile_random(b.piece, seed=582)
clay = ramp(own, [(0, "#bcae97"), (0.333, "#cabda7"), (0.667, "#af9f87"), (1, "#d5cab6")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#8e8472" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=586).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)
material(relief=0.05, tile_size=2.2, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height + 1.1 * turn * w.tilt * b.brick))
