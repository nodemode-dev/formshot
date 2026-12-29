# Art Nouveau tulip wallpaper, 50 cm across: stylised tulips on long crossing stems with ribbon leaves, dark outlines, plum and green on cream
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def petal(px, py, a, l, w):                  # round petal from 0, 0 along angle a, widest at two thirds
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    if u < 0 or u > 1:
        return -abs(v) - 0.5 * l * max(-u, u - 1) - 0.002
    return 2.6 * w * u ** 0.8 * (1 - u) ** 0.5 - abs(v)
@helper
def bend(d, slope):                          # distance to a curve from its height and its slope
    return abs(d) / sqrt(1 + slope * slope)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#e6dcc0"
    c = mix(c, "#d7caa4", 0.5 * ink(0.004 - abs(near(x * 12, 1)) / 12))
    for k in range(2):
        px, py = near(x - 0.5 * k, 1), near(y - k, 2)
        s = 1
        if k == 1:
            s = -1
        w = 0.25 * cos(1.5708 * (py + 1))
        ax = abs(px)
        e = ax - 0.25 - 0.22 * cos(3.14159 * py)
        c = mix(c, "#33422f", ink(0.022 - bend(e, 0.69 * sin(3.14159 * py))))
        c = mix(c, "#7c9163", ink(0.013 - bend(e, 0.69 * sin(3.14159 * py))))
        d, v = frond(ax - 0.02, py - 0.98, -1.35, 0.95, 0.05, 0.03)
        c = mix(c, "#33422f", ink(d + 0.009))
        c = mix(c, "#8fa673", ink(d))
        c = mix(c, "#5e744c", ink(min(d, 0.006 - abs(v))))
    for k in range(2):
        px, py = near(x - 0.5 * k, 1), near(y - k, 2)
        ax = abs(px)
        for X, A, L, W, K in ((0.0, -1.57, 0.44, 0.13, "#8c4562"), (0.04, -1.2, 0.46, 0.085, "#a85a76"), (0.0, -1.57, 0.3, 0.07, "#c98598")):
            d = petal(ax - X, py - 0.3, A, L, W)
            c = mix(c, "#33222c", ink(d + 0.011))
            c = mix(c, K, ink(d))
        c = mix(c, "#33422f", ink(0.05 - hypot(ax, py - 0.3)))
        c = mix(c, "#7c9163", ink(0.036 - hypot(ax, py - 0.3)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=512)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=513)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=514), amount=0.04, freq=4, seed=515)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=516).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0025, tile_size=0.5, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
