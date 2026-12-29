# Garter stitch knit, 12 cm across: ridges of interlocked bumps with deep furrows, every row knitted, berry pink wool
fluffy = 0.3       # loose fibres
deep   = 0.75       # how far the stitches stand out from each other
chart = [[int(c) for c in r] for r in "0 1".split()]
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
@pixel(units=14, out="height id ply up")
def knit(x, y):
    q = y * 20 / 14
    h, i, j, p = vee(x, q)
    me = 1 + i % 14 + 14 * (j % 20)
    if chart[j % 2][i % 1] > 0:
        h = 0
    g, a, b, s = purl(x, q)
    if chart[b % 2][a % 1] > 0 and g > h:
        h, p, me = g, s, 1 + a % 14 + 14 * (b % 20)
    up = 0
    for m in range(3):
        for n in range(3):
            u, w = x + (m - 1) * 0.7, q + (n - 1) * 0.9
            up += chart[floor(w) % 2][floor(u) % 1] / 9
    return h, me, p, 1 - up
k    = knit()
r    = tile_random(k.id, seed=687).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=797)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=291)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=121)
yarn = "#b14a6b" * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.014, tile_size=0.12, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.62 * k.height + deep * -0.7 * k.up + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
