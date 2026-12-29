# Dandelion clock wallpaper, 80 cm across: seed heads of fine rays on thin stems, loose seeds blowing away, chalk white on dove blue
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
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
clocks = [
    (0.24, 0.3, 0.16, 26), (0.72, 0.55, 0.19, 30), (0.4, 0.86, 0.13, 22)]
seeds = [
    (0.181, 0.661, -0.798, 0.05), (0.198, 0.49, -0.511, 0.05), (0.48, 0.458, -0.924, 0.05), (0.254, 0.692, -0.816, 0.05), (0.675, 0.787, 0.159, 0.05),
    (0.944, 0.235, -0.973, 0.05), (0.735, 0.576, -1.037, 0.05), (0.678, 0.873, 0.104, 0.05), (0.216, 0.299, -1.388, 0.05)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = mix("#8ba0ab", "#9db0b6", 0.5 + 0.5 * sin(6.28318 * y))
    for X, Y, W, N in clocks:
        px, py = near(x - X, 1), near(y - Y, 1)
        q = px - 0.12 * py * py * 2
        c = mix(c, "#dfe5dd", ink(min(0.0022 - abs(q), min(py, 0.42 - py))))
        r, a = hypot(px, py), atan2(py, px)
        for Z, M, F in ((1, N, 0), (0.72, N - 6, 0.1)):
            s = 6.28318 / M
            k = round((a + F) / s)
            g = near(a + F - k * s, 6.28318)
            l = W * Z * (0.94 + 0.12 * rnd(k % M, 1, 231))
            c = mix(c, "#e9ede4", 0.8 * ink(min(0.0009 - r * abs(sin(g)), l - r)))
            u, v = r * cos(g) - l, r * sin(g)
            e, b = hypot(u, v), atan2(v, u)
            c = mix(c, "#f0f1ea", ink(min(0.0007 + 0.0004 * Z - e * abs(sin(near(b, 0.42))), 0.03 * Z - e) - 9 * step(1.5, abs(b)) ))
        c = mix(c, "#6b5f4a", ink(0.011 - r))
    for X, Y, A, L in seeds:
        px, py = near(x - X, 1), near(y - Y, 1)
        u, v = px * cos(A) + py * sin(A), py * cos(A) - px * sin(A)
        c = mix(c, "#f0f1ea", ink(min(0.001 - abs(v), min(u, L - u))))
        d, w = leaf(px, py, A + 3.1416, 0.018, 0.0028)
        c = mix(c, "#6b5f4a", ink(d))
        e, b = hypot(u - L, v), atan2(v, u - L)
        c = mix(c, "#f0f1ea", ink(min(0.0009 - e * abs(sin(near(b, 0.36))), 0.026 - e) - 9 * step(1.35, abs(b))))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=719)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=720)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=721), amount=0.04, freq=4, seed=722)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=723).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0031, tile_size=0.8, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
