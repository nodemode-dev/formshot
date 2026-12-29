# Header bond brickwork, 72 cm across: nothing but brick ends, vitrified blue-grey faces with a glassy skin and a few red ones, fine lime joints
grime = 0.5        # soot and weather on the wall
shades = 0.6       # how much the bricks differ in tone
@pixel(units=12, out="id")
def lay(x, y):
    j = floor(y / 1.2)

    return 1 + 20 * j + floor((x + j % 2) / 2) % 6
w    = lay()
b    = bricks(id=w, size=0.1, joint=0.007, variety=0.6, chips=0.3, pits=0.2, recess=0.1, hollow=0.35, smear=0.08, aged=0.25, spots=0.6, seed=171)
own  = tile_random(b.piece, seed=172)
clay = ramp(own, [(0, "#4d4f56"), (0.35, "#60646e"), (0.6, "#767a81"), (0.8, "#4a4a4f"), (0.9, "#825142")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = clay * (1 + shades * 0.7 * (tile_random(b.piece, seed=173).value - 0.5))
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#cfc6b4" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=176).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.1, tile_size=0.72, base=surface(albedo=wall, roughness=mix(0.92, 0.38 + 0.3 * b.speck + 0.2 * own.value, b.brick), height=b.height))
