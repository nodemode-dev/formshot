# Blue painted porcelain, 28 cm across: brushed cobalt vine scrolls with curling tendrils and round flowers on white glaze, washes of paler blue
wash = 0.5         # strength of the pale wash
gloss = 0.5        # how glossy it is
@pixel(units=1, out="height id a b t s")
def scroll(x, y):
    q = 695
    ys = y * 4
    j = floor(ys)
    xs = x * 4
    i = floor(xs)
    u, v = i % 4, j % 4
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    d, an = hypot(a, b), atan2(b, a)
    m = 1 if (u + v) % 2 > 0.5 else -1
    g = an * m / 6.2832
    g = g - floor(g)
    r0 = 0.14 + 0.3 * g
    ink = smoothstep(abs(d - r0), 0.022 * (0.45 + 0.6 * g), 0.006) * smoothstep(d, 0.485, 0.46)
    q1 = fract(an * 7 / 6.2832 + 0.1)
    lf = 1 - ((d - r0 - 0.05) / 0.048) ** 2 - ((q1 - 0.5 - (d - r0) * 2.2) / 0.2) ** 2
    lf2 = 1 - ((d - r0 + 0.045) / 0.04) ** 2 - ((q1 - 0.2 + (d - r0) * 2.2) / 0.17) ** 2
    lv = max(smoothstep(lf, 0, 0.15) * (g > 0.12) * (d < 0.47), smoothstep(lf2, 0, 0.15) * (g > 0.3) * 0.8)
    fl_ = 0.075 + 0.03 * abs(cos(an * 2.5 + 3 * rnd(u, v, q + 1)))
    s = smoothstep(d, fl_, fl_ - 0.012)
    pr = smoothstep(abs(d - fl_), 0.012, 0.004)
    c = hypot(0.5 - abs(a), 0.5 - abs(b))
    an4 = atan2(0.5 - abs(b), 0.5 - abs(a))
    pt = 0.14 * abs(cos(an4 * 3)) ** 0.5 + 0.02
    fo = smoothstep(c, pt, pt - 0.015)
    t = max(max(ink, lv * 0.85), max(pr, max(smoothstep(d, 0.03, 0.02), max(smoothstep(abs(c - pt), 0.013, 0.004), smoothstep(c, 0.035, 0.025)))))
    s = max(s, max(fo, lv * 0.6))
    return h, (1 + u + 4 * v) * (h > 0), a, b, t, s
p    = scroll()
ed   = warp(p.t, amount=0.004, freq=16, octaves=3, seed=702)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=711)
load = warp(fbm(freq=14, octaves=4, gain=0.65, seed=719), amount=0.02, seed=730)
blue = ramp(load, [(0.2, "#5579b8"), (0.5, "#2f519b"), (0.8, "#1f3474")])
material(relief=0.002, tile_size=0.28, base=surface(albedo=mix(mix(mix("#e0e4e4", "#eef0ee", soft), "#8fabd4", p.s * wash * (0.5 + 0.7 * load)), blue, ed.smoothstep(0.1, 0.75)),
    roughness=((0.07 + 0.06 * soft) * (1.5 - gloss)).clamp(0.02, 1), height=0.6 + 0.3 * soft - 0.06 * ed))
