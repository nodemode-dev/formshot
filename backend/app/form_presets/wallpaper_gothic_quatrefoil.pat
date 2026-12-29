# Gothic revival wallpaper, 50 cm across: pointed quatrefoils in tracery with small fleurons, brick red, gold and deep blue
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
@pixel(units=4, out="color")
def drawn(x, y):
    c = "#7d2f2a"
    px, py = near(x - 0.5, 1), near(y - 0.5, 1)
    ax, ay = abs(px), abs(py)
    q = -1
    for X, Y in ((0.2, 0), (0, 0.2)):
        q = max(q, 0.215 - hypot(ax - X, ay - Y))
    q = max(q, 0.27 - ax - ay)
    g = max(0.02 - abs(q + 0.02), 0.007 - abs(q + 0.065))
    c = mix(c, "#2f4362", ink(q))
    c = mix(c, "#cfa556", ink(g))
    c = mix(c, "#cfa556", ink(0.006 - abs(q - 0.035)))
    r, a = hypot(px, py), atan2(py, px)
    c = mix(c, "#e6d2a0", ink(0.2 * (0.25 + 0.75 * abs(cos(2 * a)) ** 2.5) - r))
    c = mix(c, "#7d2f2a", ink(0.13 * (0.25 + 0.75 * abs(cos(2 * a)) ** 2.5) - r))
    c = mix(c, "#cfa556", ink(0.03 - r))
    for k in range(4):
        b = 0.7854 + 1.5708 * k
        d, v = leaf(px, py, b, 0.2, 0.025)
        c = mix(c, "#cfa556", ink(d))
    u, v = near(x, 1), near(y, 1)
    r, a = hypot(u, v), atan2(v, u)
    c = mix(c, "#cfa556", ink(0.155 * (0.45 + 0.55 * abs(cos(2 * a)) ** 0.8) - r))
    c = mix(c, "#2f4362", ink(0.12 * (0.4 + 0.6 * abs(cos(2 * a)) ** 0.8) - r))
    c = mix(c, "#e6d2a0", ink(0.028 - r))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=35)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=36)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=37), amount=0.04, freq=4, seed=38)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=39).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0025, tile_size=0.5, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
