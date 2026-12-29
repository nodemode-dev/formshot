# Mirror work embroidery, 30 cm across: little round mirrors held by stitched rims, petals in pink, yellow and green on indigo cotton
sheen = 0.5   # shine of the threads
tarnish = 0.3   # clouding of the mirrors
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def petal(px, py, a, l, w):                  # round petal from 0, 0 along angle a, widest at two thirds
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    if u < 0 or u > 1:
        return -abs(v) - 0.5 * l * max(-u, u - 1) - 0.002
    return 2.6 * w * u ** 0.8 * (1 - u) ** 0.5 - abs(v)
@helper
def thr(v, w):                               # round thread, w wide, laid side by side: 1 on top, 0 between
    return sqrt(max(1 - (2 * near(v, w) / w) ** 2, 0))
@pixel(units=3, out="color on up lit mirror")
def drawn(x, y):
    c, on, up, lit, m = "#d8407a", 0, 0, 0.5, 0
    for k in range(2):
        px, py = near(x - 0.5 * k, 1), near(y - 0.5 * k, 1)
        r, t = hypot(px, py), atan2(py, px)
        R = 0.17 - 0.06 * k
        n = 12 - 4 * k
        s = 6.28318 / n
        q = near(t, s)
        o = floor(t / s + 0.5) % 2
        d = petal(r * cos(q) - R - 0.03, r * sin(q), 0, 0.14 - 0.03 * k, 0.038)
        a = ink(d)
        K = "#e2b23a"
        if o == 1:
            K = "#d8407a"
        if k == 1:
            K = "#4f9f6a"
        c, on, up, lit = mix(c, K, a), max(on, a), max(up, 0.7 * smoothstep(d, -0.005, 0.02)), mix(lit, 0.2 + 0.8 * thr(r * sin(q), 0.012), a)
        d = 0.03 - abs(r - R - 0.012)
        a = ink(d)
        K = "#efe6d2"
        if k == 1:
            K = "#e8763a"
        c, on, up, lit = mix(c, K, a), max(on, a), max(up, a * sqrt(max(1 - ((r - R - 0.012) / 0.031) ** 2, 0))), mix(lit, 0.15 + 0.85 * thr(t * R + 0.4 * r, 0.0185), a)
        if r < R - 0.017:
            m, on, up, lit = 1, 0, 0.12, 0.5
            c = mix("#d9dee0", "#b9c2c6", smoothstep(noise(x, y, 0.15, 0.15, 751), -0.2, 0.4))
        a = ink(0.018 - hypot(r - R - 0.225 + 0.05 * k, near(t - 0.5 * s, s) * 0.36))
        c, on, up, lit = mix(c, "#efe6d2", a), max(on, a), max(up, a), mix(lit, 0.8, a)
    return c, on, up, lit, m
p    = drawn()
@pixel(units=130, out="height tone")
def cloth_(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.2 * noise(x, y, 2, 26, 488), y - j - 0.5 + 0.2 * noise(x, y, 26, 2, 489)
    top = (i + j) % 2
    u, v = sqrt(max(1 - 4 * a * a, 0)) * (0.55 + 0.45 * top), sqrt(max(1 - 4 * b * b, 0)) * (1 - 0.45 * top)
    if u > v:
        return u, 0.3 + 0.4 * rnd(i, 1, 490) + 0.3 * noise(x, y, 0.4, 5, 491)
    return v, 0.3 + 0.4 * rnd(j, 2, 490) + 0.3 * noise(x, y, 5, 0.4, 492)
w    = cloth_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=469)
soft = fbm(freq=6, octaves=6, gain=0.65, seed=470)
cloth = mix("#2a3266", "#3c4785", soft) * (0.66 + 0.34 * w.tone + 0.14 * fuzz)
yarn = p.color * (0.55 + 0.42 * p.lit + 0.16 * fuzz)
glas = p.color * (1 - 0.25 * tarnish * soft)
material(relief=0.0045, tile_size=0.3, base=surface(albedo=mix(mix(cloth, yarn, p.on), glas, p.mirror), roughness=mix(mix(0.9, (0.72 - 0.35 * sheen * p.lit + 0.12 * fuzz).clamp(0.15, 1), p.on), 0.08 + 0.4 * tarnish * soft, p.mirror), height=0.2 * soft * (1 - p.mirror) + 0.1 * w.height * (1 - p.on) * (1 - p.mirror) + 0.6 * p.up, metallic=p.mirror))
