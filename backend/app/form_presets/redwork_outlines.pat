# Redwork embroidery, 40 cm across: teapots and flower baskets outlined in stem stitch with turkey-red thread on white kitchen cotton
sheen = 0.45   # shine of the threads
slack = 0.4   # how much the cloth puckers
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
@helper
def thr(v, w):                               # round thread, w wide, laid side by side: 1 on top, 0 between
    return sqrt(max(1 - (2 * near(v, w) / w) ** 2, 0))
lines_ = [
    (0.72, 0.52, 0.691, 0.605), (0.691, 0.605, 0.61, 0.667), (0.61, 0.667, 0.5, 0.69), (0.5, 0.69, 0.39, 0.667), (0.39, 0.667, 0.309, 0.605), (0.309, 0.605, 0.28, 0.52),
    (0.28, 0.52, 0.309, 0.435), (0.309, 0.435, 0.39, 0.373), (0.39, 0.373, 0.5, 0.35), (0.5, 0.35, 0.61, 0.373), (0.61, 0.373, 0.691, 0.435), (0.691, 0.435, 0.72, 0.52),
    (0.4, 0.37, 0.45, 0.344), (0.45, 0.344, 0.55, 0.344), (0.55, 0.344, 0.6, 0.37), (0.5, 0.33, 0.5, 0.31), (0.243, 0.613, 0.194, 0.572), (0.194, 0.572, 0.181, 0.509),
    (0.181, 0.509, 0.208, 0.451), (0.208, 0.451, 0.264, 0.421), (0.7, 0.48, 0.8, 0.4), (0.8, 0.4, 0.85, 0.4), (0.71, 0.58, 0.85, 0.4), (0.38, 0.7, 0.62, 0.7),
    (0.55, 0.53, 0.515, 0.578), (0.515, 0.578, 0.46, 0.559), (0.46, 0.559, 0.46, 0.501), (0.46, 0.501, 0.515, 0.482), (0.515, 0.482, 0.55, 0.53), (1.34, 1.55, 1.42, 1.75),
    (1.42, 1.75, 1.58, 1.75), (1.58, 1.75, 1.66, 1.55), (1.3, 1.55, 1.7, 1.55), (1.37, 1.62, 1.63, 1.62), (1.31, 1.52, 1.329, 1.399), (1.329, 1.399, 1.382, 1.301),
    (1.382, 1.301, 1.458, 1.247), (1.458, 1.247, 1.542, 1.247), (1.542, 1.247, 1.618, 1.301), (1.618, 1.301, 1.671, 1.399), (1.671, 1.399, 1.69, 1.52),
    (1.5, 1.55, 1.5, 1.32), (1.42, 1.55, 1.38, 1.38), (1.58, 1.55, 1.62, 1.38)]
buds = [
    (1.5, 1.3, 0.06), (1.37, 1.36, 0.05), (1.63, 1.36, 0.05), (0.5, 0.53, 0.1), (1.5, 0.5, 0.15), (0.5, 1.5, 0.15)]
@pixel(units=2, out="color on up lit")
def drawn(x, y):
    x, y = (x + 0.23) % 2, (y + 0.2) % 2
    c, on, up, lit = "#b3202c", 0, 0, 0
    for X, Y, X1, Y1 in lines_:
        px, py = near(x - X, 2), near(y - Y, 2)
        d, t = line(px, py, 0, 0, X1 - X, Y1 - Y)
        l = hypot(X1 - X, Y1 - Y)
        s = (px * (Y1 - Y) - py * (X1 - X)) / l
        if d < 0.0145:
            on = max(on, ink(0.0135 - d))
            z = thr(t * l + 1.6 * s, 0.032)
            up, lit = max(up, sqrt(1 - (d / 0.0146) ** 2) * (0.4 + 0.6 * z)), 0.2 + 0.8 * z
    for X, Y, R in buds:
        px, py = near(x - X, 2), near(y - Y, 2)
        r, a = hypot(px, py), atan2(py, px)
        n = near(a, 0.7854)
        u, v = r * cos(n) - 0.62 * R, r * sin(n)
        d = 0.0125 - abs(oval(u, v, 0, 0.42 * R, 0.2 * R))
        d = max(d, 0.17 * R - r)
        a = ink(d)
        on, up, lit = max(on, a), max(up, 0.7 * a), mix(lit, 0.2 + 0.8 * thr(u + v, 0.03), a)
    for K in range(2):
        d = 0.011 - abs(near(x * (1 - K) + y * K, 1) - 0.0)
        q = near((x * K + y * (1 - K)), 0.06)
        a = ink(min(d, 0.019 - abs(q)))
        on, up, lit = max(on, a), max(up, 0.6 * a), mix(lit, 0.7, a)
    return c, on, up, lit
p    = drawn()
@pixel(units=170, out="height tone")
def cloth_(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.2 * noise(x, y, 2, 26, 460), y - j - 0.5 + 0.2 * noise(x, y, 26, 2, 461)
    top = (i + j) % 2
    u, v = sqrt(max(1 - 4 * a * a, 0)) * (0.55 + 0.45 * top), sqrt(max(1 - 4 * b * b, 0)) * (1 - 0.45 * top)
    if u > v:
        return u, 0.3 + 0.4 * rnd(i, 1, 462) + 0.3 * noise(x, y, 0.4, 5, 463)
    return v, 0.3 + 0.4 * rnd(j, 2, 462) + 0.3 * noise(x, y, 5, 0.4, 464)
w    = cloth_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=461)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=462)
dirt = fbm(freq=6, octaves=6, gain=0.62, seed=463)
cloth = "#ebe8e0" * (0.62 + 0.3 * w.tone + 0.16 * w.height + 0.1 * fuzz + 0.06 * dirt)
yarn = p.color * (0.55 + 0.42 * p.lit + 0.16 * fuzz)
material(relief=0.0044, tile_size=0.4, base=surface(albedo=mix(cloth, yarn, p.on), roughness=mix(0.92, (0.72 - 0.36 * sheen * p.lit + 0.14 * fuzz).clamp(0.15, 1), p.on), height=slack * hang + 0.12 * w.height * (1 - p.on) + p.on * (0.16 + 0.55 * p.up) + 0.03 * fuzz))
