# Porcelain relief on blue, 30 cm across: white moulded garlands, rosettes and acanthus sprigs laid on matt pale blue stoneware
crisp = 0.6        # sharpness of the relief
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t")
def sprigs(x, y):
    q = 94
    ys = y * 3
    j = floor(ys)
    xs = x * 3
    i = floor(xs)
    u, v = i % 3, j % 3
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    d, an = hypot(a, b), atan2(b, a)
    pt = abs(cos(an * 4))
    ro = 0.13 * (0.62 + 0.38 * pt ** 0.6) - d
    h = 0
    if ro > 0:
        h = 0.35 + 0.4 * smoothstep(ro, 0, 0.03) - 0.25 * smoothstep(pt, 0.35, 0.1) * smoothstep(d, 0.03, 0.06)
    if d < 0.032:
        h = 0.65 + 0.35 * sqrt(1 - (d / 0.032) ** 2)
    ax = 0.5 - abs(a)
    sw = 0.22 + 0.55 * ax * (0.5 - 0.0) + 0.6 * ax * ax * 0
    yy = b + 0.5
    dr = yy - (0.12 + 0.17 * cos(3.1416 * a * 1.0) ** 1.0)
    for k in range(2):
        c = 0.16 + 0.19 * cos(3.1416 * a) if k == 0 else 1.2
        e = b + 0.5 - c
        w = 0.02 + 0.028 * cos(3.1416 * a)
        lf = fract(a * 13 + 0.5 * (e > 0) - sign(e) * abs(e) * 5 * sign(a))
        l1 = 1 - (e / (w * 1.5)) ** 2 - ((lf - 0.5) / 0.5) ** 2
        if l1 > 0:
            h = max(h, 0.3 + 0.35 * sqrt(l1))
    by = 0.44 - b
    th = atan2(a, by)
    r = hypot(a, by)
    pf = abs(cos(th * 3.6))
    fa = 0.23 * (0.5 + 0.5 * cos(th * 1.1)) * (0.62 + 0.38 * pf ** 0.5) - r
    if fa > 0 and abs(th) < 1.31:
        h = max(h, 0.25 + 0.4 * smoothstep(fa, 0, 0.03) * (0.6 + 0.4 * smoothstep(pf, 0.1, 0.5)) - 0.12 * smoothstep(pf, 0.96, 1) * smoothstep(r, 0.05, 0.08))
    if r < 0.035:
        h = max(h, 0.55 + 0.3 * sqrt(1 - (r / 0.035) ** 2))
    kn = hypot(0.5 - abs(a), b + 0.33)
    if kn < 0.05:
        h = max(h, 0.4 + 0.4 * sqrt(1 - (kn / 0.05) ** 2))
    t = smoothstep(h, 0.05, 0.25)
    return h, (1 + u + 3 * v) * (h > 0), a, b, t
p    = sprigs()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=105)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=112)
pit  = scatter(count=700, size=0.0018, scale=(0.3, 1), seed=121)
material(relief=0.012, tile_size=0.3, base=surface(albedo=mix(mix("#7d9dc4", "#9cb8d8", 0.5 * soft + 0.5 * fine), mix("#dcdedd", "#f0f0ec", p.height + 0.2 * soft), p.t),
    roughness=0.6 + 0.12 * fine, height=(p.height * (0.7 + 0.5 * crisp) + 0.03 * soft + 0.02 * fine - 0.03 * pit.height) * (0.4 + 1.2 * depth)))
