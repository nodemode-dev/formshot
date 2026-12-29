# Clinker brick wall, 1.1 m across: overburnt misfits, swollen, twisted and glassy, purple, black and rust, some standing far out of the wall
burnt = 0.6        # how many bricks are burnt black and glassy
crooked = 0.6      # how far they stand out and lean
@pixel(units=20, out="id lean")
def lay(x, y):
    j = floor(y / 1.4285714 + 0.09 * fbm(x, y, 5, 2.5, 71))
    jj = (j + 14) % 14
    u = (x + 4 * rnd(jj, 1, 5) + 0.10 * fbm(x, y, 1, 2, 74)) % 20
    k = floor(u / 4)
    me = 1 + k + 5 * jj
    return me, (rnd(me, 1, 8) - 0.35) * 1.4 + (rnd(me, 2, 8) - 0.5) * 1.2 * (u - 4 * k - 2) / 2 + (rnd(me, 3, 8) - 0.5) * 0.8 * (y / 1.4285714 - j - 0.5)
w    = lay()
b    = bricks(id=w.id, size=0.0714, joint=0.009, variety=1, chips=0.6, pits=0.6, recess=0.3, hollow=0.35, smear=0.08, aged=0.25, spots=0.9, worn=0.2, creased=0.5, seed=411)
own  = tile_random(b.piece, seed=412)
clay = ramp(own, [(0, "#563c38"), (0.25, "#73493c"), (0.5, "#875d4a"), (0.75, "#674c4e"), (1, "#8d6956")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#8f8574" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
char = (tile_random(b.piece, seed=415).value + 0.35 * (b.mottle - 0.5) - 1 + 0.75 * burnt).smoothstep(0, 0.12) * b.brick
wall = mix(wall, mix("#2b272b", "#54464c", b.speck), 0.85 * char)
material(relief=0.0714, tile_size=1.1, base=surface(albedo=wall, roughness=mix(0.93, 0.84 - 0.5 * char, b.brick), height=b.height + crooked * w.lean * b.brick))
