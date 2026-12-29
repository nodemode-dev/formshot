# Blackwork embroidery, 25 cm across: counted black silk patterns, each lozenge filled with another lattice, corded outlines on fine linen
sheen = 0.6   # shine of the threads
slack = 0.25   # how much the cloth puckers
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def thr(v, w):                               # round thread, w wide, laid side by side: 1 on top, 0 between
    return sqrt(max(1 - (2 * near(v, w) / w) ** 2, 0))
@pixel(units=48, out="color on up lit")
def drawn(x, y):
    x += 1.3
    y += 0.7
    a, b = (x + y) / 24, (x - y) / 24
    i, j = floor(a), floor(b)
    n = (i + 2 * j) % 4
    u, v = near(x, 1), near(y, 1)
    d = 9
    if n == 0:
        d = min(abs(near(x, 4)), abs(near(y, 4)))
        d = min(d, max(abs(abs(near(x - 2, 4)) + abs(near(y - 2, 4)) - 1) * 0.7, 0))
    if n == 1:
        d = min(abs(near(x + y, 4)), abs(near(x - y, 4))) * 0.7
        d = min(d, max(min(abs(near(x - 2, 4)), abs(near(y, 4))), abs(near(x - 2, 4)) + abs(near(y, 4)) - 1))
    if n == 2:
        s = near(x, 6)
        t = near(y - 3 * (round(x / 6) % 2), 6)
        d = max(min(min(abs(s), abs(t)), abs(abs(s) - abs(t)) * 0.7), hypot(s, t) - 2.2)
    if n == 3:
        d = min(abs(near(y, 2)) + 9 * step(2, (x + 2 * floor(y / 2 + 0.5)) % 4), abs(near(x, 2)) + 9 * step(2, (y + 2 * floor(x / 2 + 0.5)) % 4))
    e = min(min(near(a, 1), 1) * 0 + abs(near(a, 1)), abs(near(b, 1))) * 24 * 0.7071
    on = ink(0.16 - d) * step(0.9, e)
    l = 0.7 + 0.3 * sin(6.28318 * (x + y))
    z = thr(x * 1.0 + 0.2 * y, 1.0)
    g = ink(0.62 - e)
    on = max(on, g)
    up = max(on * 0.4, g * sqrt(max(1 - (e / 0.63) ** 2, 0)) * (0.6 + 0.4 * z))
    lit = mix(l, 0.3 + 0.7 * z, g)
    c = "#34323a"
    return c, on, up, lit
p    = drawn()
@pixel(units=96, out="height tone")
def cloth_(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.2 * noise(x, y, 2, 26, 327), y - j - 0.5 + 0.2 * noise(x, y, 26, 2, 328)
    top = (i + j) % 2
    u, v = sqrt(max(1 - 4 * a * a, 0)) * (0.55 + 0.45 * top), sqrt(max(1 - 4 * b * b, 0)) * (1 - 0.45 * top)
    if u > v:
        return u, 0.3 + 0.4 * rnd(i, 1, 329) + 0.3 * noise(x, y, 0.4, 5, 330)
    return v, 0.3 + 0.4 * rnd(j, 2, 329) + 0.3 * noise(x, y, 5, 0.4, 331)
w    = cloth_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=328)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=329)
dirt = fbm(freq=6, octaves=6, gain=0.62, seed=330)
cloth = "#e2d8c2" * (0.62 + 0.3 * w.tone + 0.16 * w.height + 0.1 * fuzz + 0.06 * dirt)
yarn = p.color * (0.55 + 0.42 * p.lit + 0.16 * fuzz)
material(relief=0.003, tile_size=0.25, base=surface(albedo=mix(cloth, yarn, p.on), roughness=mix(0.92, (0.72 - 0.36 * sheen * p.lit + 0.14 * fuzz).clamp(0.15, 1), p.on), height=slack * hang + 0.12 * w.height * (1 - p.on) + p.on * (0.16 + 0.55 * p.up) + 0.03 * fuzz))
