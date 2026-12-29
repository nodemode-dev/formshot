# Suzani medallions, 90 cm across: great round flowers in rings of couched silk, crimson, plum and ochre, with hooked leaves on cream cotton
sheen = 0.7   # shine of the threads
slack = 0.25   # how much the cloth puckers
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def thr(v, w):                               # round thread, w wide, laid side by side: 1 on top, 0 between
    return sqrt(max(1 - (2 * near(v, w) / w) ** 2, 0))
@pixel(units=2, out="color on up lit")
def drawn(x, y):
    c, on, up, lit = "#a82a38", 0, 0, 0.5
    for k in range(2):
        for G, R, T in ((0, 0.62, 0), (1, 0.3, 1)):
            px, py = near(x - 0.5 - G - k, 2), near(y - 0.5 - k, 2)
            r, t = hypot(px, py), atan2(py, px)
            d = R - 0.03 * (0.5 + 0.5 * cos(16 * t)) - r
            a = ink(d)
            z = r / R
            K = "#a82a38"
            if z < 0.8 - 0.05 * cos(16 * t):
                K = "#e9dfc6"
            if z < 0.73 - 0.05 * cos(16 * t):
                K = "#4a2540"
            if z < 0.55 - 0.06 * cos(8 * t):
                K = "#cf7f35"
            if z < 0.4 - 0.06 * cos(8 * t):
                K = "#a82a38"
            if z < 0.2:
                K = "#e9c566"
            l = 0.1 + 0.9 * thr(r, 0.018)
            l = l * (0.75 + 0.35 * thr(t * 14, 0.6 / max(z, 0.2)))
            c, on, up, lit = mix(c, K, a), max(on, a), mix(up, 0.4 + 0.4 * thr(r, 0.018), a), mix(lit, l, a)
            n = 10 - 2 * G
            s = 6.28318 / n
            m = near(t + 0.0, s)
            u, v = r * cos(m) - R - 0.035, r * sin(m)
            d, w = frond(u, v, 0.75, 0.24 - 0.09 * G, 0.045 - 0.012 * G, -0.05)
            a = ink(d)
            K = mix("#3f6450", "#6f8a4a", G)
            c, on, up, lit = mix(c, K, a), max(on, a), mix(up, 0.6, a), mix(lit, 0.1 + 0.9 * thr(u + v, 0.02), a)
    return c, on, up, lit
p    = drawn()
@pixel(units=150, out="height tone")
def cloth_(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.2 * noise(x, y, 2, 26, 799), y - j - 0.5 + 0.2 * noise(x, y, 26, 2, 800)
    top = (i + j) % 2
    u, v = sqrt(max(1 - 4 * a * a, 0)) * (0.55 + 0.45 * top), sqrt(max(1 - 4 * b * b, 0)) * (1 - 0.45 * top)
    if u > v:
        return u, 0.3 + 0.4 * rnd(i, 1, 801) + 0.3 * noise(x, y, 0.4, 5, 802)
    return v, 0.3 + 0.4 * rnd(j, 2, 801) + 0.3 * noise(x, y, 5, 0.4, 803)
w    = cloth_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=800)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=801)
dirt = fbm(freq=6, octaves=6, gain=0.62, seed=802)
cloth = "#e8dfca" * (0.62 + 0.3 * w.tone + 0.16 * w.height + 0.1 * fuzz + 0.06 * dirt)
yarn = p.color * (0.55 + 0.42 * p.lit + 0.16 * fuzz)
material(relief=0.0114, tile_size=0.9, base=surface(albedo=mix(cloth, yarn, p.on), roughness=mix(0.92, (0.6 - 0.36 * sheen * p.lit + 0.14 * fuzz).clamp(0.15, 1), p.on), height=slack * hang + 0.12 * w.height * (1 - p.on) + p.on * (0.16 + 0.55 * p.up) + 0.03 * fuzz))
