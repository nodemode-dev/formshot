# Smocked rib knit, 22 cm across: upright ribs drawn together in pairs by short bars so that lozenges open between them, camel wool
fluffy = 0.3       # loose fibres
pulled = 0.7       # how tightly the ribs are drawn together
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
@pixel(units=24, out="height id ply up")
def smock(x, y):
    q = y * 1.25
    best, me, ply, up = 0, 0, 0, 0
    g, a, b, s = purl(x, q)
    best, me, ply, up = 0.25 * g, 1 + a % 24 + 24 * (b % 30), s, 0
    for n in range(3):
        c = floor(x / 3) + n - 1
        t = cos(6.2832 * y / 12)
        way = (1 if c % 2 < 1 else -1) * t
        cx = 3 * c + 1.5 + 1.0 * pulled * way * (0.55 + 0.45 * abs(t))
        d = (x - cx) / 0.95
        if abs(d) < 1:
            z = sqrt(1 - d * d)
            h, i, j, p = vee(d + 5, q)
            if 0.45 + 0.4 * z + 0.15 * h > best:
                best, me, ply, up = 0.45 + 0.4 * z + 0.15 * h, 1000 + (c % 8) * 40 + (j % 30) + 400 * i, p, z
    for m in range(2):
        k = floor(y / 6 + 0.5)
        cc = 6 * floor(x / 6) + 6 * m + (3 if k % 2 < 1 else 0)
        dx, dy = (x - cc) / 1.35, (y - 6 * k) / 0.85
        r = 1 - dx * dx - dy * dy
        if r > 0:
            z = 0.75 + 0.45 * sqrt(r)
            f = abs(sin(3.14159 * 1.5 * dy + 1.5708))
            if z > best:
                best, me, ply, up = z - 0.14 * (1 - f), 3000 + (cc % 24) + 30 * (k % 4), sin(12 * dx), 0.7 + 0.3 * f
    return best, me, ply, up
k    = smock()
r    = tile_random(k.id, seed=682).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=548)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=254)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=384)
yarn = "#b98f5f" * (0.55 + 0.45 * k.up) * (0.4 + 0.55 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.026, tile_size=0.22, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
