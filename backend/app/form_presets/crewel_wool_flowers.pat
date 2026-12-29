# Crewel embroidery, 50 cm across: wool flowers and curling leaves in long and short stitch with couched lattice hearts on linen twill
sheen = 0.15   # shine of the threads
slack = 0.25   # how much the cloth puckers
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@helper
def thr(v, w):                               # round thread, w wide, laid side by side: 1 on top, 0 between
    return sqrt(max(1 - (2 * near(v, w) / w) ** 2, 0))
sprays = [
    (0, 0.62, -1.1, 0.5, 0.11, 0.05, "#4f7a6b"), (0, 0.75, -2.2, 0.45, 0.1, -0.05, "#7d9a5a"), (0, 0.5, -0.5, 0.42, 0.09, -0.04, "#7d9a5a"),
    (0, 0.42, -2.7, 0.4, 0.09, 0.05, "#4f7a6b")]
@pixel(units=2, out="color on up lit")
def drawn(x, y):
    c, on, up, lit = "#8a5a3a", 0, 0, 0.5
    for k in range(2):
        X, Y = x - 0.5 - k, y - k
        e = near(X - 0.13 * sin(3.14159 * Y), 1) * 0 + near(X - 0.13 * sin(3.14159 * Y), 2)
        d = 0.026 - bend(e, 0.41 * cos(3.14159 * Y))
        a = ink(d)
        c, on, up, lit = mix(c, "#7a5a36", a), max(on, a), mix(up, 0.6, a), mix(lit, 0.3 + 0.7 * thr(Y * 2.0 + abs(e) * 1.4, 0.05), a)
        for U, V, A, L, W, B, K in sprays:
            px, py = near(X - U - 0.13 * sin(3.14159 * V), 2), near(Y - V, 2)
            d, v = frond(px, py, A, L, W, B)
            a = ink(d)
            s = px * cos(A) + py * sin(A)
            K = mix(K, "#cfd6a0", smoothstep(abs(v), 0.0, 0.09) * 0.0 + 0.55 * smoothstep(s / L + 0.25 * noise(x, y, 0.015, 0.015, 711), 0.55, 0.95))
            c, on, up, lit = mix(c, K, a), max(on, a), mix(up, 0.5 + 0.4 * smoothstep(d, 0, 0.05), a), mix(lit, 0.15 + 0.85 * thr(s - 0.8 * abs(v), 0.02) * step(0.006, abs(v)), a)
        px, py = near(X + 0.02, 2), near(Y - 0.0, 2)
        r, t = hypot(px, py), atan2(py, px)
        for R, N, K, F in ((0.4, 7, "#a8453a", 0), (0.29, 7, "#dd8f5a", 0.45), (0.19, 7, "#efd9a0", 0)):
            d = bloom(px, py, R, N, 0.22, F)
            a = ink(d)
            z = mix(K, "#6f2a2c", 0.55 * smoothstep(r / R + 0.3 * noise(x, y, 0.02, 0.02, 712), 0.75, 0.45))
            c, on, up, lit = mix(c, z, a), max(on, a), mix(up, 0.45 + 0.5 * smoothstep(d, 0, 0.06), a), mix(lit, 0.1 + 0.9 * thr(t * 0.27, 0.0209), a)
        a = ink(0.115 - r)
        g = max(ink(0.006 - abs(near(px + py, 0.05)) * 0.7), ink(0.006 - abs(near(px - py, 0.05)) * 0.7))
        c, on, up, lit = mix(c, mix("#33564f", "#ecd48a", g), a), max(on, a), mix(up, 0.5 + 0.4 * g, a), mix(lit, 0.4 + 0.5 * g + 0.3 * thr(px, 0.018), a)
    return c, on, up, lit
p    = drawn()
@pixel(units=96, out="height tone")
def cloth_(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5 + 0.2 * noise(x, y, 2, 26, 102), y - j - 0.5 + 0.2 * noise(x, y, 26, 2, 103)
    top = (i + j) % 2
    u, v = sqrt(max(1 - 4 * a * a, 0)) * (0.55 + 0.45 * top), sqrt(max(1 - 4 * b * b, 0)) * (1 - 0.45 * top)
    if u > v:
        return u, 0.3 + 0.4 * rnd(i, 1, 104) + 0.3 * noise(x, y, 0.4, 5, 105)
    return v, 0.3 + 0.4 * rnd(j, 2, 104) + 0.3 * noise(x, y, 5, 0.4, 106)
w    = cloth_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=103)
hang = fbm(freq=4, octaves=4, gain=0.45, seed=104)
dirt = fbm(freq=6, octaves=6, gain=0.62, seed=105)
cloth = "#ddd0b4" * (0.62 + 0.3 * w.tone + 0.16 * w.height + 0.1 * fuzz + 0.06 * dirt)
yarn = p.color * (0.55 + 0.42 * p.lit + 0.16 * fuzz)
material(relief=0.0085, tile_size=0.5, base=surface(albedo=mix(cloth, yarn, p.on), roughness=mix(0.92, (0.85 - 0.36 * sheen * p.lit + 0.14 * fuzz).clamp(0.15, 1), p.on), height=slack * hang + 0.12 * w.height * (1 - p.on) + p.on * (0.16 + 0.55 * p.up) + 0.03 * fuzz))
