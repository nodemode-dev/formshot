# Two-colour glove knit, 16 cm across: squares with small flowers and chequers inside a fine grid, scottish glove knitting in black and white
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "11111111111111111111111111 10000011000001101011101010 10111100111101000010110001 10111100111101100101011000 10110100101101001010101101 10111100111101110101010110 11000000000011101010101011 11000000000011110101010101 10111100111101011010101011 10110100101101101101010100 10111100111101000110101001 10111100111101100011010000 10000011000001010101110101 11111111111111111111111111 11010111010101000001100000 10000101100011011110011110 11001010110001011110011110 10010101011011011010010110 11101010101101011110011110 11010101010111100000000001 11101010101011100000000001 10110101010111011110011110 11011010101001011010010110 10001101010011011110011110 11000110100001011110011110 10101011101011000001100000".split()]
tone = ["#e9e3d6", "#2d2c30"]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=52, out="height id ply color")
def knit(x, y):
    h, i, j, p = vee(x, y * 52 / 52)
    return h, 1 + i % 52 + 52 * (j % 52), p, tone[chart[j % 26][i % 26]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=808).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=310)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=716)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=546)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.007, tile_size=0.16, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
