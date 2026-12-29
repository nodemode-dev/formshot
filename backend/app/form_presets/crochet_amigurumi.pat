# Amigurumi crochet, 8 cm across: tight single crochet of a stuffed toy, small slanting knots in rows, soft peach cotton
fluffy = 0.3       # loose fibres
@pixel(units=14, out="height id ply")
def hook(x, y):
    best, me, ply = 0, 0, 0
    for m in range(2):
        j = floor(y + 0.35) - m + 1
        u = x + 0.5 * (j % 2) + 0.2 * (j % 14) / 14 * 5
        i = floor(u)
        a, b = u - i - 0.5, y + 0.35 - j
        for s in (-1, 1):
            d, t = line(a, b, s * 0.06, 0.12, s * 0.36, -0.62)
            w = 0.17 + 0.09 * t
            if d < w:
                z = (0.55 + 0.3 * t) * (0.55 + 0.45 * sqrt(1 - (d / w) ** 2)) + 0.12 * (1 - m)
                if z > best:
                    best, me, ply = z, 1 + i % 14 + 14 * (j % 14) + 300 * (s + 1), sin(9 * t + 9 * d)
        d, t = line(a, b, -0.42, 0.02, 0.42, 0.1)
        if d < 0.13 and 0.3 + 0.45 * sqrt(1 - (d / 0.13) ** 2) > best:
            best, me, ply = 0.3 + 0.45 * sqrt(1 - (d / 0.13) ** 2), 1200 + i % 14 + 14 * (j % 14), sin(12 * t)
    return best, me, ply
k    = hook()
r    = tile_random(k.id, seed=583).value
fuzz = fbm(freq=128, octaves=5, gain=1.0, seed=597)
slow = fbm(freq=3, octaves=5, gain=0.6, seed=843)
hair = scratches(count=400, length=(0.01, 0.045), width=0.0009, angle_spread=180, curve=1.0, seed=865)
yarn = "#e3a789" * (0.35 + 0.7 * k.height + 0.3 * fuzz + 0.14 * r + 0.2 * (slow - 0.5) + 0.05 * k.ply)
material(relief=0.008, tile_size=0.08, base=surface(albedo=mix(yarn, "#e0d8c8", hair * fluffy * 0.45), roughness=0.93 - 0.06 * k.height + 0.05 * fuzz, height=0.8 * k.height + 0.035 * k.ply + 0.05 * fuzz + 0.03 * hair))
