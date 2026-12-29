# Cross stitch sampler bands, 30 cm across: turkey-red bands of zigzags, stars, trees and hearts counted on white linen, village style
sheen = 0.35   # shine of the threads
slack = 0.25   # how much the cloth puckers
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@pixel(units=48, out="color on up lit")
def drawn(x, y):
    fx, fy = x, y
    x, y = floor(x) + 0.5, floor(y) + 0.5
    c = "#000000"
    on = 0
    j = y - 48 * floor(y / 48)
    if 0.6 - abs(j - 1.5) > 0:
        c, on = "#a8323a", 1
    if 0.6 - abs(j - 4.5 - abs(near(x, 8)) * 0.75) > 0:
        c, on = "#a8323a", 1
    if 0.6 - abs(j - 6.5 - abs(near(x, 8)) * 0.75) > 0:
        c, on = "#a8323a", 1
    if 0.6 - abs(j - 11.5) > 0:
        c, on = "#a8323a", 1
    u, v = near(x - 6, 12), j - 18.5
    if min(5.2 - max(abs(u), abs(v)), 0.9 - min(min(abs(u), abs(v)), abs(abs(u) - abs(v)))) > 0:
        c, on = "#a8323a", 1
    if 0.8 - hypot(near(x, 12), v) > 0:
        c, on = "#a8323a", 1
    if 0.6 - abs(j - 25.5) > 0:
        c, on = "#a8323a", 1
    u, v = near(x - 8, 16), j - 32.0
    if min(min(4.6 - abs(u) - 0.9 * (4 - v) * 0.5, v + 5), 4.2 - v) - 1.6 * step(1.5, abs(near(v, 3))) * 0 > 0:
        c, on = "#a8323a", 1
    if min(0.9 - abs(u), 6 - v) * step(0, v) > 0:
        c, on = "#a8323a", 1
    u = near(x, 16)
    if min(3.4 - abs(abs(u) - 1.6) * 1.0 - abs(v + 1.5) * 1.0 * step(v, -1.5) - (v + 1.5) * step(-1.5, v) * 0.6, 3.6 - abs(u) - (v + 1) * step(-1, v)) > 0:
        c, on = "#a8323a", 1
    if 0.6 - abs(j - 39.5) > 0:
        c, on = "#a8323a", 1
    if (0.6 - abs(near(j - 43.5, 40) )) * 1.0 - 9 * step(2, (x - 0.5) % 6) > 0:
        c, on = "#a8323a", 1
    if min(0.6 - abs(near(x - 1.5, 6) - 0.0), 1.6 - abs(j - 43.5)) > 0:
        c, on = "#a8323a", 1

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
@pixel(units=96, out="height tone")
def cloth_(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.2 * noise(x, y, 2, 26, 519), y - j - 0.5 + 0.2 * noise(x, y, 26, 2, 520)
    top = (i + j) % 2
    u, v = sqrt(max(1 - 4 * a * a, 0)) * (0.55 + 0.45 * top), sqrt(max(1 - 4 * b * b, 0)) * (1 - 0.45 * top)
    if u > v:
        return u, 0.3 + 0.4 * rnd(i, 1, 521) + 0.3 * noise(x, y, 0.4, 5, 522)
    return v, 0.3 + 0.4 * rnd(j, 2, 521) + 0.3 * noise(x, y, 5, 0.4, 523)
w    = cloth_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=520)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=521)
dirt = fbm(freq=6, octaves=6, gain=0.62, seed=522)
cloth = "#e8e4da" * (0.62 + 0.3 * w.tone + 0.16 * w.height + 0.1 * fuzz + 0.06 * dirt)
yarn = p.color * (0.55 + 0.42 * p.lit + 0.16 * fuzz)
material(relief=0.0044, tile_size=0.3, base=surface(albedo=mix(cloth, yarn, p.on), roughness=mix(0.92, (0.72 - 0.36 * sheen * p.lit + 0.14 * fuzz).clamp(0.15, 1), p.on), height=slack * hang + 0.12 * w.height * (1 - p.on) + p.on * (0.16 + 0.55 * p.up) + 0.03 * fuzz))
