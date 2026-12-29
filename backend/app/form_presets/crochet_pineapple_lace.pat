# Pineapple crochet lace, 30 cm across: drop-shaped pineapples of small arches rising from a fan, set in open net, vintage linen thread
fluffy = 0.3       # loose fibres
@pixel(units=4, out="height id ply")
def hook(x, y):
    j = floor(y / 2)
    o = 0.5 * 0 + 1.0 * (j % 2)
    i = floor((x - o) / 2)
    px, py = x - o - 2 * i - 1, y - 2 * j
    best, me, ply = 0, 0, 0
    w = 0.62 * sqrt(max(sin(3.14159 * clamp((py - 0.12) / 1.75, 0, 1) ** 1.35), 0)) * smoothstep(py, 0.1, 0.4)
    inside = w - abs(px)
    if inside > 0 and py < 1.45:
        v = (1.45 - py) * 7
        n = floor(v)
        t = v - n
        g = px * 6.5 + 0.5 * (n % 2)
        m = floor(g)
        f = g - m - 0.5
        d = abs(t - 0.1 - 0.75 * sqrt(max(1 - (2 * f) ** 2, 0))) / (0.2 + 0.5 * abs(f))
        if d < 1:
            best, me, ply = 0.8 * sqrt(1 - d * d), 1 + (n + 2) * 12 + m, sin(14 * f)
    if inside > 0 and py >= 1.42 and py < 1.86:
        a = atan2(px, 2.05 - py) * 7
        m = floor(a)
        best, me, ply = 0.9 * sqrt(max(1 - ((a - m - 0.5) * 2.1) ** 2, 0)), 400 + m, sin(30 * py)
    d = abs(inside) / 0.05
    if d < 1 and py > 0.1 and py < 1.9 and w > 0.02:
        best, me, ply = sqrt(1 - d * d) * (0.8 + 0.2 * sin(40 * py)), 500 + floor(py * 6), sin(40 * py + 5 * d)
    if inside < 0:
        for s in (-1, 1):
            u = (x + s * y) * 3
            c = floor(u + 0.5)
            d = abs(u - c) / 0.17
            if d < 1 and 0.6 * sqrt(1 - d * d) > best:
                best, me, ply = 0.6 * sqrt(1 - d * d) * (0.85 + 0.15 * cos(18.85 * (x - s * y))), 600 + 40 * (s + 1) + c % 12, sin(20 * (x - s * y) + 3 * d)
        kx, ky = (x * 3) - floor(x * 3 + 0.0) - 0.5, 0
    return best, me + 1000 * (i % 2) + 2000 * j if me > 0 else 0, ply
k    = hook()
seen = k.height.smoothstep(0.06, 0.22)
r    = tile_random(k.id, seed=211).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=409)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=495)
hair = scratches(count=300, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=765)
yarn = "#d9caa5" * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.01, tile_size=0.3, base=surface(albedo=mix(mix("#40332c", yarn, seen), "#e0d8c8", hair * fluffy * 0.45 * seen), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply * seen + 0.05 * fuzz + 0.03 * hair))
