# Ribbon trellis wallpaper, 60 cm across: blue ribbons crossing as a trellis, a rosebud with leaves on every crossing, small sprigs inside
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
@helper
def bloom(px, py, r, n, deep, turn):         # flower outline with n petals
    return r * (1 - deep + deep * abs(cos(0.5 * n * (atan2(py, px) - turn))) ** 0.7) - hypot(px, py)
@pixel(units=4, out="color")
def drawn(x, y):
    c = "#f0e8d4"
    c = mix(c, "#e6dcc2", 0.6 * ink(0.1 - abs(near(x * 8, 1))))
    a, b = x + y, x - y
    m, n = round(a), round(b)
    for d, s, k in ((a - m, b, 0), (b - n, a, 1)):
        d = d * 0.7071
        c = mix(c, "#5f7d9c", ink(0.052 - abs(d)))
        c = mix(c, "#8fabc4", ink(0.034 - abs(d + 0.006)))
        c = mix(c, "#c4d3dd", ink(0.006 - abs(d + 0.016)))
        c = mix(c, "#46617f", 0.5 * ink(0.05 - abs(d)) * smoothstep(abs(s - round(s)), 0.16, 0.08) * k)
    cx, cy = (m + n) / 2, (m - n) / 2
    px, py = x - cx, y - cy
    for A in (0.5, 2.64, -1.57):
        d, v = leaf(px, py, A, 0.24, 0.05)
        c = mix(c, "#6d8d5b", ink(d))
        c = mix(c, "#49663f", ink(min(d, 0.005 - abs(v))))
    c = mix(c, "#b5485a", ink(bloom(px, py, 0.125, 5, 0.18, 0.3)))
    c = mix(c, "#d98290", ink(bloom(px + 0.008, py + 0.012, 0.09, 5, 0.2, 0.9)))
    c = mix(c, "#f0b9bb", ink(bloom(px + 0.012, py + 0.02, 0.05, 3, 0.25, 0.2)))
    q = hypot(px + 0.01, py + 0.015)
    c = mix(c, "#a23c50", ink(min(0.006 - abs(q - 0.022 - 0.012 * (atan2(py, px) + 3.14)), 0.09 - q)))
    u, v = near(a - 0.5, 1), near(b - 0.5, 1)
    px, py = (u + v) / 2, (u - v) / 2
    for A in (-1.57, -0.7, -2.44):
        d, e = leaf(px, py - 0.06, A, 0.11, 0.02)
        c = mix(c, "#8ba578", ink(d))
    c = mix(c, "#c9a24b", ink(0.018 - hypot(px, py - 0.07)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=536)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=537)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=538), amount=0.04, freq=4, seed=539)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=540).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0027, tile_size=0.6, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
