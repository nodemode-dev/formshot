# Crochet star motifs, 36 cm across: pointed stars in gold and white wool joined at their tips, openwork winter garland lace over dark blue
fluffy = 0.3       # loose fibres
tone = ["#e9e0cb", "#d9ab45", "#e9e0cb", "#c98a5a"]
@pixel(units=3, out="height id ply color")
def hook(x, y):
    i, j = floor(x), floor(y)
    p, q = x - i - 0.5, y - j - 0.5
    who = i + 3 * j
    a, r = atan2(q, p), hypot(p, q) * 2
    if r > 1.03:
        p, q = 0.5 - abs(p), 0.5 - abs(q)
        a, r, who = atan2(q, p), hypot(p, q) * 2.6, 40 + round(x) % 3 + 3 * (round(y) % 3)
    k = floor(a / 0.7854 + 0.5)
    c = abs(a - k * 0.7854) / 0.3927
    tip = (0.46 + 0.52 * (1 - c) ** 1.3)
    e = r / tip
    ring = e * 4.5
    n = floor(ring)
    t = ring - n
    u = a * (3 + 2.2 * n) * 1.2732 
    m = floor(u)
    z = sqrt(max(1 - ((u - m - 0.5) * 2 / 0.95) ** 2, 0)) * (0.55 + 0.45 * smoothstep(min(t, 1 - t), 0, 0.3))
    if e < 0.13:
        z = 0
    if e > 0.93:
        z = 0.95 * sqrt(max(1 - ((e - 1.0) / 0.07) ** 2, 0)) * (0.7 + 0.3 * cos(60 * a))
    if n == 2 and c > 0.55:
        z = z * smoothstep(abs(t - 0.5), 0.3, 0.42)
    if e > 1.07:
        z = 0
    return z, 1 + who * 400 + n * 60 + (m % 60), sin(9 * t + 9 * (u - m)), tone[(n + who) % 4]
k    = hook()
seen = k.height.smoothstep(0.06, 0.22)
r    = tile_random(k.id, seed=828).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=418)
slow = fbm(freq=6, octaves=5, gain=0.6, seed=856)
hair = scratches(count=700, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=358)
yarn = k.color * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.012, tile_size=0.36, base=surface(albedo=mix(mix("#26344e", yarn, seen), "#e0d8c8", hair * fluffy * 0.45 * seen), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply * seen + 0.05 * fuzz + 0.03 * hair))
