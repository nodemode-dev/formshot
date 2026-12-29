# Lice pattern knit, 30 cm across: black jacket sprinkled with single white stitches, borders in red and white, setesdal style cardigan
fluffy = 0.3       # loose fibres
wash   = 0.15       # faded in the wash
chart = [[int(c) for c in r] for r in "000000000000 000000000000 000000000000 000100000100 000000000000 000000000000 000000000000 000000000000 000000000000 000000000000 100000100000 000000000000 000000000000 000000000000 000000000000 000000000000 000000000000 000100000100 000000000000 000000000000 000000000000 000000000000 000000000000 000000000000 100000100000 000000000000 000000000000 000000000000 222222222222 202020202020 333333333333 330333330333 300033300033 330333330333 333333333333 020202020202 222222222222 000000000000 100000100000 000000000000".split()]
tone = ["#2e2d31", "#e8e1d2", "#e8e1d2", "#a3312f"]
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
    h, i, j, p = vee(x, y * 80 / 48)
    return h, 1 + i % 48 + 48 * (j % 80), p, tone[chart[j % 40][i % 12]]
k    = knit()
dye  = mix(k.color, "#b9b0a2", wash * 0.5)
r    = tile_random(k.id, seed=496).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=510)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=84)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=506)
yarn = dye * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.01, tile_size=0.3, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
