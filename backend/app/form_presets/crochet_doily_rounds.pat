# Crochet doily, 30 cm across: round lace mat with rings of trebles, arches and picots spreading from the middle, ecru cotton over slate
fluffy = 0.3       # loose fibres
rings_ = [(0.05, 0.13, 12, 0), (0.13, 0.24, 24, 0), (0.24, 0.35, 12, 1), (0.35, 0.47, 12, 2), (0.47, 0.57, 72, 0), (0.57, 0.68, 24, 1), (0.68, 0.82, 24, 2), (0.82, 0.88, 120, 0), (0.88, 0.99, 36, 1)]
@pixel(units=2, out="height id ply")
def hook(x, y):
    p, q = x - 1, y - 1
    r, big = hypot(p, q), 1
    if r > 1.0:
        p, q = 1 - abs(p), 1 - abs(q)
        r, big = hypot(p, q) / 0.41, 0
    a = atan2(q, p) / 6.2832 + 0.5
    best, me, ply = 0, 0, 0
    for ra, rb, n, kind in rings_:
        if r > ra and r <= rb:
            t = (r - ra) / (rb - ra)
            u = a * n
            m = floor(u)
            f = u - m - 0.5
            w = r * 6.2832 / n
            if kind < 1:
                best = sqrt(max(1 - (f * w / 0.017) ** 2, 0)) if w > 0.034 else sqrt(max(1 - (f * 2.05) ** 2, 0))
                me, ply = m, sin(16 * t + 5 * f)
            if kind == 1:
                d = abs(t - 0.12 - 0.72 * sqrt(max(1 - (2 * f) ** 2, 0))) * (rb - ra) / (0.013 * (1 + 0.8 * abs(f)))
                best = sqrt(max(1 - d * d, 0))
                me, ply = m, sin(30 * f)
            if kind == 2:
                g = clamp(f / (0.16 + 0.3 * t), -1.01, 1.01)
                v = (g + 1) * 2.5
                best = sqrt(max(1 - ((v - floor(v) - 0.5) * 2.05) ** 2, 0)) * (abs(g) < 1)
                me, ply = m * 5 + floor(v), sin(14 * t)
            e = min(r - ra, rb - r) / 0.014
            if e < 1 and kind < 3:
                c = 0.95 * sqrt(1 - e * e) * (0.75 + 0.25 * cos(6.2832 * a * 6 * n))
                if c > best:
                    best, me = c, 3000 + floor(a * 6 * n)
            me = me + 100 * floor(ra * 40) + 7000 * big
    return best, 1 + me, ply
k    = hook()
seen = k.height.smoothstep(0.06, 0.22)
r    = tile_random(k.id, seed=30).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=48)
slow = fbm(freq=4, octaves=5, gain=0.6, seed=746)
hair = scratches(count=300, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=756)
yarn = "#e6dabd" * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.01, tile_size=0.3, base=surface(albedo=mix(mix("#3c4452", yarn, seen), "#e0d8c8", hair * fluffy * 0.45 * seen), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply * seen + 0.05 * fuzz + 0.03 * hair))
