# Pennant pattern knit, 20 cm across: small flags of knit and purl stitches in rows, gansey triangles in petrol blue
fluffy = 0.3       # loose fibres
deep   = 0.8       # how far the stitches stand out from each other
chart = [[int(c) for c in r] for r in "100000000000 110000000000 111000000000 111100000000 111110000000 111111000000 111111100000 111111110000 111111111000 111111111100 111111111110 111111111111".split()]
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
    x, y = (x + 5.5) % 36, (y + 3.3) % 36
    q = y * 48 / 36
    h, i, j, p = vee(x, q)
    me = 1 + i % 36 + 36 * (j % 48)
    if chart[j % 12][i % 12] > 0:
        h = 0
    g, a, b, s = purl(x, q)
    if chart[b % 12][a % 12] > 0 and g > h:
        h, p, me = g, s, 1 + a % 36 + 36 * (b % 48)
    up = 0
    for m in range(3):
        for n in range(3):
            u, w = x + (m - 1) * 0.7, q + (n - 1) * 0.9
            up += chart[floor(w) % 12][floor(u) % 12] / 9
    return h, me, p, 1 - up
k    = knit()
r    = tile_random(k.id, seed=105).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=691)
slow = fbm(freq=5, octaves=5, gain=0.6, seed=413)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=767)
yarn = "#35677c" * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.012, tile_size=0.2, base=surface(albedo=mix(yarn, "#e6decf", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.62 * k.height + deep * 0.7 * k.up + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
