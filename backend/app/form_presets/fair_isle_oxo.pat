# Fair Isle OXO knit, 24 cm across: rings and crosses in turn, ground colours shading from cream to madder in every band
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "010101010101010101010101 000011111110000100000001 000100000001000110000011 001000000000100010000010 010000010000010001000100 100000010000001001000100 100000010000001000101000 100000010000001000111000 100111111111001000010000 100000010000001000111000 100000010000001000101000 100000010000001001000100 010000010000010001000100 001000000000100010000010 000100000001000110000011 000011111110000100000001".split()]
tone = ["#dccdae", "#7c2f35", "#5a3350", "#d9b36c", "#2f4663", "#cf9145"]
band = [[0, 1], [0, 1], [0, 1], [0, 2], [0, 2], [3, 4], [3, 4], [5, 4], [5, 4], [3, 4], [3, 4], [0, 2], [0, 2], [0, 1], [0, 1], [0, 1]]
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
    return h, 1 + i % 48 + 48 * (j % 64), p, tone[band[j % 16][chart[j % 16][i % 24]]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=710).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=280)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=418)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=476)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.01, tile_size=0.24, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
