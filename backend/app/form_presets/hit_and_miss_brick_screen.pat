# Hit-and-miss brick screen, 95 cm across: open brickwork, every other place left out so that dark gaps run in steps across the wall, pale grey brick
grime = 0.4        # soot and weather
shades = 0.5       # how much the bricks differ
@pixel(units=18, out="id hole")
def lay(x, y):
    j = floor(y / 1.5)
    u = (x + 3 * (j % 2)) % 18
    k = floor(u / 6)
    a = u - 6 * k
    e = min(min(a - 4, 6 - a), 0.75 - abs(y - 1.5 * j - 0.75)) + 0.03 * fbm(x, y, 0.5, 0.5, 61)
    if a >= 4:
        return 300 + k + 3 * j, smoothstep(e, 0.0, 0.1)
    return 1 + k + 3 * j, 0
w    = lay()
b    = bricks(id=w.id, size=0.0833, joint=0.004, variety=0.6, chips=0.4, pits=0.4, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, seed=391)
own  = tile_random(b.piece, seed=392)
clay = ramp(own, [(0, "#8a8781"), (0.333, "#9b978f"), (0.667, "#aba69c"), (1, "#7b7872")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#8f887c" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
wall = wall * (1 + shades * 0.7 * (tile_random(b.piece, seed=397).value - 0.5))
soot = fbm(freq=3, octaves=9, gain=0.63, seed=399).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)
wall = mix(wall, "#24211f", 0.95 * w.hole)
material(relief=0.0833, tile_size=0.95, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=mix(b.height, -1.9, w.hole)))
