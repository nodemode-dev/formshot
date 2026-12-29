# Monk bond brickwork, 1.125 m across: two long bricks and one brick end in turn, medieval Baltic brick, orange red, wide struck joints
grime = 0.5        # soot and weather on the wall
shades = 0.6       # how much the bricks differ in tone
@pixel(units=20, out="id")
def lay(x, y):
    j = floor(y / 1.42857)

    u = (x + 5 * (j % 2)) % 20
    k = floor(u / 10)
    v = u - 10 * k
    return 1 + 10 * j + 3 * k + (v >= 4) + (v >= 8)
w    = lay()
b    = bricks(id=w, size=0.07143, joint=0.011, variety=0.6, chips=0.45, pits=0.2, recess=0.1, hollow=0, smear=0.2, aged=0.25, creased=0.9, worn=0.3, seed=151)
own  = tile_random(b.piece, seed=152)
clay = ramp(own, [(0, "#904f38"), (0.25, "#a65f43"), (0.5, "#b47253"), (0.75, "#804433"), (1, "#bf8a6b")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = clay * (1 + shades * 0.7 * (tile_random(b.piece, seed=153).value - 0.5))
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#c9bda6" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=156).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.07143, tile_size=1.125, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height))
