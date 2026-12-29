# Garden wall bond brickwork, 1.1 m across: three courses of long bricks to one of ends, damp old plum and brown brick, green at the joints
grime = 0.5        # soot and weather on the wall
shades = 0.6       # how much the bricks differ in tone
@pixel(units=20, out="id")
def lay(x, y):
    j = floor(y / 1.66667)

    k = j % 4
    if k == 3:
        return 1 + 40 * j + floor((x + 1) / 2) % 10
    return 1 + 40 * j + floor((x + 2 * (k % 2)) / 4) % 5
w    = lay()
b    = bricks(id=w, size=0.08333, joint=0.0055, variety=0.6, chips=0.3, pits=0.2, recess=0.3, hollow=0.35, smear=0.08, aged=0.6, spalled=0.15, worn=0.35, seed=211)
own  = tile_random(b.piece, seed=212)
clay = ramp(own, [(0, "#573c37"), (0.25, "#68483f"), (0.5, "#78564a"), (0.75, "#655149"), (1, "#856758")]) * 4 * mix("#a4a6ab", "#d2ccc5", b.mottle) * mix("#a9a7a5", "#cbcac8", b.speck)
clay = clay * (1 + shades * 0.7 * (tile_random(b.piece, seed=213).value - 0.5))
clay = mix(mix(clay, "#332a28", 0.6 * b.spots), "#b98a70", 0.5 * b.chip) * (0.5 + b.tone)
lime = "#a39a84" * (0.5 + b.tone)
wall = mix(lime, mix(clay, lime, 0.3 * b.film), b.brick)
soot = fbm(freq=3, octaves=9, gain=0.63, seed=216).levels(0.42, 0.78) * grime
wall = wall * mix("#ffffff", "#8f9a72", soot)

material(relief=0.08333, tile_size=1.1, base=surface(albedo=wall, roughness=mix(0.92, 0.84, b.brick), height=b.height))
