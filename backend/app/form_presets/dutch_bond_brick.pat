# Dutch bond brickwork, 1.1 m across: English cross bond, stepped stretchers and blue-grey brick ends that weave crosses through the wall
grime = 0.5        # soot and weather on the wall
shades = 0.6       # how much the bricks differ in tone
@pixel(units=20, out="id head")
def lay(x, y):
    j = floor(y / 1.25)

    if j % 2 == 0:
        return 1 + 40 * j + floor((x + 2 * (floor(j / 2) % 2)) / 4) % 5, 0
    return 1 + 40 * j + floor((x + 1) / 2) % 10, 1
w    = lay()
b    = bricks(id=w.id, size=0.0625, joint=0.0055, variety=0.6, chips=0.3, pits=0.2, recess=0.15, hollow=0.1, smear=0.08, aged=0.25, torn=0.25, seed=131)
own  = tile_random(b.piece, seed=132)
clay = ramp(own, [(0, "#975c46"), (0.333, "#a86e53"), (0.667, "#894d39"), (1, "#b37f63")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(clay, "#5b5a60" * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle), 0.9 * w.head * (tile_random(b.piece, seed=139).value - 0.45).smoothstep(0, 0.05))
clay = clay * (1 + shades * 0.7 * (tile_random(b.piece, seed=133).value - 0.5))
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#cbbfa8" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=136).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)

material(relief=0.0625, tile_size=1.1, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height))
