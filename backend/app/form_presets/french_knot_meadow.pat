# French knots and lazy daisies, 20 cm across: looped daisies, clusters of french knots and little straight stitches like a mown meadow on sage linen
sheen = 0.35   # shine of the threads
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
daisies = [
    (0.13, 0.106, 0.091, 5, 0.946, "#d9577a"), (0.158, 0.372, 0.084, 6, 0.288, "#e9a33a"), (0.15, 0.655, 0.095, 7, 0.419, "#6f78c4"),
    (0.212, 0.849, 0.087, 8, 0.47, "#e8e4da"), (0.347, 0.128, 0.084, 6, 0.368, "#6f78c4"), (0.412, 0.386, 0.078, 7, 0.035, "#e8e4da"),
    (0.399, 0.613, 0.09, 8, 0.726, "#d9577a"), (0.454, 0.902, 0.079, 5, 0.448, "#e9a33a"), (0.601, 0.139, 0.081, 7, 0.263, "#d9577a"),
    (0.671, 0.389, 0.087, 8, 0.83, "#e9a33a"), (0.631, 0.631, 0.092, 5, 0.333, "#6f78c4"), (0.681, 0.861, 0.08, 6, 0.904, "#e8e4da"),
    (0.882, 0.122, 0.09, 8, 0.177, "#6f78c4"), (0.962, 0.375, 0.082, 5, 0.695, "#e8e4da"), (0.874, 0.638, 0.078, 6, 0.956, "#d9577a"),
    (0.962, 0.851, 0.088, 7, 0.034, "#e9a33a")]
@pixel(units=1, out="color on up lit")
def drawn(x, y):
    c, on, up, lit = "#4f7a4a", 0, 0, 0.5
    for J in range(2):
        for I in range(2):
            i, j = floor(x * 26 + 0.5) - I, floor(y * 13 + 0.5) - J
            X, Y = i + 0.5 + 0.5 * rnd(i % 26, j % 13, 763), j + 0.5 + 0.4 * rnd(i % 26, j % 13, 764)
            A = 0.7 * (rnd(i % 26, j % 13, 761) - 0.5)
            px, py = (x * 26 - X) / 26, (y * 13 - Y) / 13
            u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
            l = 0.017 + 0.012 * rnd(i % 26, j % 13, 762)
            d = min(0.0042 * (1.2 - abs(v) / l) - abs(u), l - abs(v))
            a = ink(d)
            K = mix("#4f7a4a", "#a5b45a", rnd(i % 26, j % 13, 765))
            c, on, up, lit = mix(c, K, a), max(on, a), mix(up, 0.45 * smoothstep(d, 0, 0.003), a), mix(lit, 0.4 + 0.6 * thr(v + 1.5 * u, 0.006), a)
    for X, Y, R, N, T, K in daisies:
        px, py = near(x - X, 1), near(y - Y, 1)
        r, t = hypot(px, py), atan2(py, px) - T
        s = 6.28318 / N
        q = near(t, s)
        d, v = frond(r * cos(q) - 0.018, r * sin(q), 0, R - 0.01, 0.019, 0)
        e = 0.0045 - abs(d - 0.003)
        a = ink(d + 0.002)
        if r < 0.12:
            c, on, up = mix(c, mix(K, "#f0e8d4", 0.35), a), max(on, a), mix(up, 0.35 + 0.2 * smoothstep(d, 0, 0.012), a)
            lit = mix(lit, 0.2 + 0.8 * thr(v, 0.0065), a)
            c = mix(c, K, ink(e))
            up, lit = max(up, 0.85 * smoothstep(e, 0, 0.004)), mix(lit, 0.3 + 0.7 * thr(r + 2 * abs(v), 0.007), ink(e))
            for Z in range(4):
                A = 1.5708 * Z + T
                f = 0.0105
                if Z == 3:
                    f = 0
                gx, gy = px - f * cos(2.0944 * Z), py - f * sin(2.0944 * Z)
                g = 0.0095 - hypot(gx, gy)
                a = ink(g)
                z = "#e8bf45"
                if N == 6:
                    z = "#8a4a2f"
                c, on, up, lit = mix(c, z, a), max(on, a), mix(up, 0.6 + 0.6 * sqrt(clamp(g / 0.0095, 0, 1)), a), mix(lit, 0.2 + 0.8 * thr(hypot(gx, gy) + 0.002 * atan2(gy, gx) / 3.14, 0.0045), a)
    i, j = floor(x * 11), floor(y * 11)
    px, py = (x * 11 - i - 0.3 - 0.4 * rnd(i, j, 766)) / 11, (y * 11 - j - 0.3 - 0.4 * rnd(i, j, 767)) / 11
    g = 0.0085 - hypot(px, py)
    if rnd(i, j, 768) > 0.45 and on < 0.99:
        a = ink(g)
        c, on, up, lit = mix(c, mix("#e6e0d0", "#cf6f8f", step(0.72, rnd(i, j, 769))), a), max(on, a), max(up, a * (0.5 + 0.6 * sqrt(clamp(g / 0.0085, 0, 1)))), mix(lit, 0.2 + 0.8 * thr(hypot(px, py) + 0.002 * atan2(py, px) / 3.14, 0.0045), a)
    return c, on, up, lit
p    = drawn()
@pixel(units=110, out="height tone")
def cloth_(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.2 * noise(x, y, 2, 26, 640), y - j - 0.5 + 0.2 * noise(x, y, 26, 2, 641)
    top = (i + j) % 2
    u, v = sqrt(max(1 - 4 * a * a, 0)) * (0.55 + 0.45 * top), sqrt(max(1 - 4 * b * b, 0)) * (1 - 0.45 * top)
    if u > v:
        return u, 0.3 + 0.4 * rnd(i, 1, 642) + 0.3 * noise(x, y, 0.4, 5, 643)
    return v, 0.3 + 0.4 * rnd(j, 2, 642) + 0.3 * noise(x, y, 5, 0.4, 644)
w    = cloth_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=641)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=642)
dirt = fbm(freq=6, octaves=6, gain=0.62, seed=643)
cloth = "#b9c0a4" * (0.62 + 0.3 * w.tone + 0.16 * w.height + 0.1 * fuzz + 0.06 * dirt)
yarn = p.color * (0.55 + 0.42 * p.lit + 0.16 * fuzz)
material(relief=0.0045, tile_size=0.2, base=surface(albedo=mix(cloth, yarn, p.on), roughness=mix(0.92, (0.78 - 0.36 * sheen * p.lit + 0.14 * fuzz).clamp(0.15, 1), p.on), height=slack * hang + 0.12 * w.height * (1 - p.on) + p.on * (0.16 + 0.55 * p.up) + 0.03 * fuzz))
