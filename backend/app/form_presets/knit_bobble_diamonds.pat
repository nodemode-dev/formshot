# Bobble knit, 20 cm across: round bobbles at the corners of purl lozenges on smooth stockinette, tomato red wool
fluffy = 0.3       # loose fibres
raised = 0.8       # height of the bobbles
chart = [[int(c) for c in r] for r in "000000100000 000001010000 000011011000 000010001000 000100000100 001000000010 011000000011 010000000001 100000000000 010000000001 011000000011 001000000010 000100000100 000010001000 000011011000 000001010000".split()]
spots = [[6, 0], [0, 8]]
@helper
def vee(x, y):
    i = floor(x)
    u = abs(x - i - 0.5) * 2
    v = y + 0.8 * u
    j = floor(v)
    f = v - j - 0.5
    h = sqrt(max(1 - (f / 0.54) ** 2, 0)) * (0.45 + 0.55 * sqrt(max(1 - ((u - 0.52) / 0.56) ** 2, 0)))
    return h, i, j, sin(6.28 * (1.6 * u - 1.1 * f))
@helper
def purl(x, y):
    i = floor(x)
    b = y - 0.13 * cos(6.2832 * x)
    j = floor(b)
    f = b - j - 0.5
    return sqrt(max(1 - (f / 0.5) ** 2, 0)) * (0.62 + 0.38 * cos(6.2832 * (x - i - 0.5))), i, j, sin(6.2832 * (2 * x + 0.9 * f))
@pixel(units=36, out="height id ply up")
def knit(x, y):
    q = y * 48 / 36
    h, i, j, p = vee(x, q)
    me, up = 1 + i % 36 + 36 * (j % 48), 0
    g, a, b, s = purl(x, q)
    if chart[b % 16][a % 12] > 0:
        h, p, me, up = 0.75 * g + 0.25, s, 1 + a % 36 + 36 * (b % 48), 0.18
    for cx, cy in spots:
        dx, dy = x - cx, q - cy
        dx, dy = dx - 12 * round(dx / 12), (dy - 16 * round(dy / 16)) * 36 / 48
        r = hypot(dx, dy) / 1.9
        if r < 1:
            z = sqrt(1 - r * r)
            l, m, n, w = vee(dx * 1.1 + 0.5, dy * 1.2 + 0.35 * dx * dx)
            h, up, p = 0.35 * l + 0.65 * z, 0.25 + z, w
            me = 5000 + cx * 11 + cy
    return h, me, p, up
k    = knit()
r    = tile_random(k.id, seed=530).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=412)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=726)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=24)
yarn = "#b8433a" * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.02, tile_size=0.2, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.3 * k.height + raised * 0.7 * k.up + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
