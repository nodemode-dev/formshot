# Flock wallpaper, pomegranate, 90 cm across: raised crimson velvet pomegranates in pointed arches on dull gold paper
worn = 0.35   # velvet rubbed thin
pile_up = 0.7   # height of the velvet
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@pixel(units=2, out="f")
def drawn(x, y):
    best = -1
    for k in range(2):
        px, py = abs(near(x - 0.5 * k, 1)) * 2, near(y - k, 2)
        fr = 0.5 * (1 + cos(3.14159 * py))
        run = (px - fr) / sqrt(1 + (1.57 * sin(3.14159 * py)) ** 2)
        best = max(best, 0.055 - abs(run))
        lf = 0.09 * abs(sin(py * 12.566)) - abs(run + 0.1)
        best = max(best, lf - 0.012)
        r = hypot(px, py - 0.08)
        fruit = 0.34 - 0.1 * smoothstep(py, 0.0, -0.4) - r
        seeds = 0.05 - hypot(near(px, 0.13), near(py - 0.08 + 0.065 * (round(px / 0.13) % 2), 0.13))
        best = max(best, 0.03 - abs(fruit))
        best = max(best, min(fruit - 0.06, seeds))
        for a, l, w in ((-1.57, 0.36, 0.05), (-1.05, 0.3, 0.05), (1.57, 0.36, 0.06), (0.95, 0.4, 0.07), (0.35, 0.42, 0.08)):
            s = 1
            if a > 0:
                s = -1
            d, v = leaf(px, py - 0.08 + 0.26 * s, a, l, w)
            best = max(best, min(d, abs(v) - 0.012))
    f = smoothstep(best, -0.012, 0.012)
    return f
p    = drawn()
nap  = fbm(freq=128, octaves=5, gain=1.0, seed=403)
lie  = fbm(freq=8, octaves=6, gain=0.66, seed=404)
rub  = fbm(freq=14, octaves=6, gain=0.7, seed=405).smoothstep(0.52, 0.75) * worn
on   = p.f.blur(0.0012)
gold = mix("#a98a4d", "#c6a967", fbm(freq=40, octaves=5, gain=0.8, seed=406)) * (0.85 + 0.25 * lie)
velv = mix("#5a1019", "#94202b", 0.55 * nap + 0.45 * lie)
material(relief=0.004, tile_size=0.9, base=surface(albedo=mix(gold, mix(velv, "#8c4a3a", rub * 0.7), on), roughness=mix(0.42 + 0.2 * lie, 0.95, on), height=pile_up * on * (0.6 + 0.35 * nap - 0.4 * rub) + 0.05 * lie))
