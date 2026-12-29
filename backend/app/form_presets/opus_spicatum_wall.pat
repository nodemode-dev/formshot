# Opus spicatum, 1 m across: fishbone brickwork, thin Roman tiles leaning left and right in upright rows, thick lime between them
grime = 0.4        # weather and dirt
mortar = 0.5       # how full the joints are
@pixel(units=8, out="id")
def lay(x, y):
    i = floor(x / 2)
    a = x - 2 * i
    s = 1 - 2 * (i % 2)
    v = (y + s * (a - 1) * 0.85) / 0.5 + 0.12 * fbm(x, y, 1, 1, 3)
    j = floor(v)
    return 1 + i + 4 * ((j + 32) % 16)
w    = lay()
b    = bricks(id=w, size=0.0625, joint=0.017, variety=0.9, chips=0.7, pits=0.2, recess=0.2, hollow=0.35, smear=0.35, aged=0.6, worn=0.5, seed=561)
own  = tile_random(b.piece, seed=562)
clay = ramp(own, [(0, "#995a44"), (0.25, "#ad6e55"), (0.5, "#bb876b"), (0.75, "#854a3a"), (1, "#b9987b")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#cabfa9" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=566).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#a8a098", soot)
full = lime * 1.05
wall = mix(wall, full, (mortar - 0.5).clamp() * b.film)
material(relief=0.0625, tile_size=1, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=mix(b.height, b.height * 0.8 + 0.05, mortar)))
