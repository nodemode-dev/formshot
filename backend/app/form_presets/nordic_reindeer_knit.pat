# Reindeer jumper knit, 28 cm across: reindeer standing in rows above a checked band, winter jumper in charcoal and oatmeal
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "000000000000000000000000 000000000000000000000000 001000100100010000000000 001100100100110000000000 000101100110100000000000 000111111110000000000000 000001111000000000000000 000001110000000000000000 000011111000000000000000 000111111100000000000000 000110011110000000001000 000000011111111111111100 000000011111111111111100 000000011111111111111000 000000011111111111111000 000000001111111111110000 000000001110000011110000 000000001101000001011000 000000011001000001001000 000000010001100001001100 000000110000100011000100 000000100000100010000100 000000110000110011000110 000000000000000000000000 000000000000000000000000 101010101010101010101010 010101010101010101010101 000000000000000000000000 001000001000001000001000 010100010100010100010100 001000001000001000001000 000000000000000000000000".split()]
tone = ["#d8cbb2", "#43444c"]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@pixel(units=48, out="height id ply color")
def knit(x, y):
    h, i, j, p = vee(x, y * 64 / 48)
    return h, 1 + i % 48 + 48 * (j % 64), p, tone[chart[j % 32][i % 24]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=569).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=163)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=445)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=351)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.011, tile_size=0.28, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
