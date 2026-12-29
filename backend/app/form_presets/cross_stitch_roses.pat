# Cross stitch rose wreaths, 40 cm across: counted crosses in stranded cotton, wreaths of pink roses with leaves on cream even-weave
sheen = 0.5   # shine of the threads
slack = 0.25   # how much the cloth puckers
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=64, out="color on up lit")
def drawn(x, y):
    fx, fy = x, y
    x, y = floor(x) + 0.5, floor(y) + 0.5
    c = "#000000"
    on = 0
    px, py = near(x - 16, 32), near(y - 16, 32)
    r, a = hypot(px, py), atan2(py, px)
    if 1.3 - abs(r - 12.2 - 0.8 * sin(8 * a)) > 0:
        c, on = "#5f8a4f", 1
    if 1.6 - hypot(near(a * 12.2, 4.79), r - 14.2) > 0:
        c, on = "#3f6b45", 1
    if 1.5 - hypot(near(a * 12.2 + 2.4, 4.79), r - 10.2) > 0:
        c, on = "#7ea862", 1
    for k in range(4):
        A = 0.7854 + 1.5708 * k
        u, v = px - 12.2 * cos(A), py - 12.2 * sin(A)
        q = hypot(u, v)
        if 4.6 - q > 0:
            c, on = "#a32c3f", 1
        if 3.6 - hypot(u + 0.6, v + 0.6) > 0:
            c, on = "#d2566a", 1
        if 2.2 - hypot(u + 1, v + 1) > 0:
            c, on = "#f0a8ac", 1
        if 0.9 - hypot(u + 1, v + 1) > 0:
            c, on = "#a32c3f", 1
    u, v = near(x, 32), near(y, 32)
    if 3.4 - abs(u) - abs(v) > 0:
        c, on = "#4f77a5", 1
    if 1.2 - abs(u) - abs(v) > 0:
        c, on = "#e6bf57", 1
    if 0.7 - max(abs(abs(px) - 0.0), abs(abs(py) - 5.0)) * 1.0 > 0:
        c, on = "#4f77a5", 1
    if 0.7 - max(abs(abs(px) - 5.0), abs(py)) > 0:
        c, on = "#4f77a5", 1
    if 2.2 - abs(px) - abs(py) > 0:
        c, on = "#e6bf57", 1

    f, g = fx - x, fy - y
    d1, d2 = abs(f - g) * 0.7071, abs(f + g) * 0.7071
    m = max(abs(f), abs(g))
    a = sqrt(max(1 - (d1 / 0.24) ** 2, 0)) * step(m, 0.46)
    b = sqrt(max(1 - (d2 / 0.24) ** 2, 0)) * step(m, 0.46)
    q = max(0.62 * a, b)
    lit = 0.45 + 0.35 * q + 0.35 * (rnd(floor(fx), floor(fy), 701) - 0.5) + 0.18 * step(0.01, b) * sin(22 * (f - g)) + 0.12 * step(b, 0.01) * sin(22 * (f + g))
    on = on * ink(q - 0.05)
    return c, on, q, lit
p    = drawn()
@pixel(units=128, out="height tone")
def cloth_(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.2 * noise(x, y, 2, 26, 219), y - j - 0.5 + 0.2 * noise(x, y, 26, 2, 220)
    top = (i + j) % 2
    u, v = sqrt(max(1 - 4 * a * a, 0)) * (0.55 + 0.45 * top), sqrt(max(1 - 4 * b * b, 0)) * (1 - 0.45 * top)
    if u > v:
        return u, 0.3 + 0.4 * rnd(i, 1, 221) + 0.3 * noise(x, y, 0.4, 5, 222)
    return v, 0.3 + 0.4 * rnd(j, 2, 221) + 0.3 * noise(x, y, 5, 0.4, 223)
w    = cloth_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=220)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=221)
dirt = fbm(freq=6, octaves=6, gain=0.62, seed=222)
cloth = "#e3d9c3" * (0.62 + 0.3 * w.tone + 0.16 * w.height + 0.1 * fuzz + 0.06 * dirt)
yarn = p.color * (0.55 + 0.42 * p.lit + 0.16 * fuzz)
material(relief=0.0051, tile_size=0.4, base=surface(albedo=mix(cloth, yarn, p.on), roughness=mix(0.92, (0.72 - 0.36 * sheen * p.lit + 0.14 * fuzz).clamp(0.15, 1), p.on), height=slack * hang + 0.12 * w.height * (1 - p.on) + p.on * (0.16 + 0.55 * p.up) + 0.03 * fuzz))
