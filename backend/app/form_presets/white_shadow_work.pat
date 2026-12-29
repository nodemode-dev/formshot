# White shadow work on muslin, 30 cm across: fine white petals, knots and netted hearts sewn on pale mint muslin, stitched from the back so they glow
shadow = 0.6   # glow of the threads behind the cloth
slack = 0.4   # soft folds
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def leaf(px, py, a, l, w):                   # pointed leaf from 0, 0 along angle a: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    return 4 * w * u * (1 - u) - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@helper
def thr(v, w):                               # round thread, w wide, laid side by side: 1 on top, 0 between
    return sqrt(max(1 - (2 * near(v, w) / w) ** 2, 0))
@pixel(units=2, out="on up lit glow")
def drawn(x, y):
    c, on, up, lit = "#f1f1ea", 0, 0, 0.5
    sh = 0
    for k in range(2):
        px, py = near(x - 0.5 - k, 2), near(y - 0.5 - k, 2)
        s = abs(px)
        r, t = hypot(px, py), atan2(py, px)
        d = bloom(px, py, 0.34, 6, 0.4, 0)
        sh = max(sh, 0.6 * ink(d) * ink(r - 0.13))
        e = max(0.011 - abs(d), 0.009 - abs(d - 0.03))
        n = max(ink(0.007 - abs(near(px, 0.034))), ink(0.007 - abs(near(py, 0.034)))) * ink(0.105 - r)
        a = max(max(ink(e), n), ink(0.013 - abs(r - 0.115)))
        q = 0.017 - hypot(near(t, 0.5236) * 0.4, r - 0.4)
        a = max(a, ink(q))
        on, up, lit = max(on, a), max(up, a * 0.8), mix(lit, 0.5 + 0.5 * thr(t * r + r, 0.016), a)
        e = near(px - 0.17 * sin(3.14159 * (py - 0.3)) , 2)
        w = 0.01 - bend(e, 0.53 * cos(3.14159 * (py - 0.3)))
        if r > 0.4:
            a = ink(w)
            on, up, lit = max(on, a), max(up, 0.7 * a), mix(lit, 0.4 + 0.6 * thr(py, 0.022), a)
        for V, S in ((0.55, 1), (0.72, -1), (0.9, 1), (-0.55, -1), (-0.72, 1), (-0.9, -1)):
            d, v = leaf(near(px - 0.17 * sin(3.14159 * (V - 0.3)), 2), near(py - V, 2), -1.57 + 1.0 * S, 0.24, 0.048)
            a = ink(d)
            sh = max(sh, 0.0)
            on, up, lit = max(on, a), max(up, 0.9 * smoothstep(d, -0.004, 0.02)), mix(lit, 0.2 + 0.8 * thr(v * 0.6 + near(py - V, 2), 0.013), a)
    return on, up, lit, sh
p    = drawn()
@pixel(units=190, out="height tone")
def cloth_(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.2 * noise(x, y, 2, 26, 127), y - j - 0.5 + 0.2 * noise(x, y, 26, 2, 128)
    top = (i + j) % 2
    u, v = sqrt(max(1 - 4 * a * a, 0)) * (0.55 + 0.45 * top), sqrt(max(1 - 4 * b * b, 0)) * (1 - 0.45 * top)
    if u > v:
        return u, 0.3 + 0.4 * rnd(i, 1, 129) + 0.3 * noise(x, y, 0.4, 5, 130)
    return v, 0.3 + 0.4 * rnd(j, 2, 129) + 0.3 * noise(x, y, 5, 0.4, 131)
w    = cloth_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=108)
hang = warp(fbm(freq=3, octaves=4, gain=0.42, seed=109), amount=0.06, freq=3, seed=110)
cloth = mix("#a3c9b8", "#e3eee4", shadow * p.glow * 1.3) * (0.76 + 0.2 * w.tone + 0.1 * fuzz)
yarn = "#eeeee6" * (0.72 + 0.24 * p.lit + 0.08 * fuzz)
material(relief=0.004, tile_size=0.3, base=surface(albedo=mix(cloth, yarn, p.on), roughness=0.86 - 0.3 * p.on * p.lit, height=slack * hang + 0.08 * w.height + 0.28 * p.up + 0.05 * p.glow))
