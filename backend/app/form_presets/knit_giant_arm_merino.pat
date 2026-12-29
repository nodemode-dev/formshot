# Giant arm knit blanket, 60 cm across: arm-knitted throw in unspun merino roving thick as a wrist, purl side with big interlocked loops, soft combed fibres in powder blue
fluffy = 0.4       # loose fibres
@pixel(units=6, out="height id along across")
def big(x, y):
    best, me, al, ac = 0, 0, 0, 0
    for m in range(3):
        j = floor(y) + m - 1
        for n in range(20):
            t0, t1 = 6.2832 * (n - 2) / 16, 6.2832 * (n - 1) / 16
            i = floor(x)
            ax, bx = i + t0 / 6.2832 + 0.2 * sin(2 * t0), i + t1 / 6.2832 + 0.2 * sin(2 * t1)
            ay, by = j + 0.5 - 0.84 * cos(t0), j + 0.5 - 0.84 * cos(t1)
            d, t = line(x, y, ax, ay, bx, by)
            f = d / 0.235
            if f < 1:
                c = cos(t0 + (t1 - t0) * t)
                z = 0.6 * sqrt(1 - f * f) + 0.36 * c * c
                if z > best:
                    s = (x - ax) * (by - ay) - (y - ay) * (bx - ax)
                    best, me, al, ac = z, 1 + (i % 6) + 6 * (j % 6), n + t, f * (1 if s > 0 else -1)
    return best, me, al, ac
k    = big()
r    = tile_random(k.id, seed=161).value
@pixel(units=6, out="out")
def comb(x, y):
    c, l = k.across(x, y), k.along(x, y)
    return 0.5 + 0.35 * sin(13 * c + 4 * noise(x, y, 0.5, 0.5, 162) + 0.6 * sin(0.7854 * l)) + 0.3 * noise(x, y, 0.12, 0.12, 163)
fib  = comb()
fuzz = fbm(freq=110, octaves=5, gain=0.9, seed=164)
hair = scratches(count=900, length=(0.04, 0.16), width=0.0008, angle_spread=180, curve=1.0, seed=165)
wool = ramp((0.62 * k.height + 0.2 * fib + 0.15 * fuzz + 0.1 * r).clamp(), [(0, "#44586b"), (0.4, "#86a0b4"), (0.75, "#b5c8d4"), (1, "#d6e0e5")])
material(relief=0.1, tile_size=0.6, base=surface(albedo=mix(wool, "#e6ebec", hair * fluffy * 0.6), roughness=0.9 + 0.06 * fuzz, height=0.9 * k.height + 0.035 * fib + 0.02 * fuzz + 0.012 * hair))
