# Waffle crochet, 14 cm across: thick raised grid with deep square pockets, posts wrapped round the front, washcloth and blanket in pale mint
fluffy = 0.3       # loose fibres
@pixel(units=6, out="height id ply")
def hook(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    best, me, ply = 0.1, 0, 0
    for s in range(3):
        c = (s - 1) * 0.25
        d = (a - c) / 0.14
        if abs(d) < 1:
            z = 0.18 + 0.16 * sqrt(1 - d * d) * abs(cos(6.2832 * b))
            if z > best:
                best, me, ply = z, 1 + i + 6 * j + 40 * s, sin(20 * b + 3 * d)
    e = min(b + 0.5, 0.5 - b)
    d = e / 0.2
    if d < 1:
        u = x * 3
        w = u - floor(u) - 0.5
        z = 0.3 + 0.42 * sqrt(1 - d * d) * (0.65 + 0.35 * cos(6.2832 * w))
        if z > best:
            best, me, ply = z, 300 + floor(u) + 20 * (round(y) % 6), sin(9 * w + 14 * b)
    d = min(a + 0.5, 0.5 - a) / 0.17
    if d < 1:
        z = 0.42 + 0.55 * sqrt(1 - d * d) * (0.86 + 0.14 * cos(12.566 * b))
        if z > best:
            best, me, ply = z, 700 + (round(x) % 6) + 6 * floor(y * 2), sin(16 * b + 12 * a)
    return best, me, ply
k    = hook()
r    = tile_random(k.id, seed=355).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=265)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=223)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=429)
yarn = "#a9cdb8" * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.04, tile_size=0.14, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
