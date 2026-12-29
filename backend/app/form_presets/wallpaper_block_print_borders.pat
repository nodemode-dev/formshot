# Block-printed border paper, 60 cm across: rows of printed borders: swags, running scrolls, leaves, beads and dentils in brick, blue and ochre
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
@pixel(units=6, out="color")
def drawn(x, y):
    c = "#ead9b5"
    Y = y - 3 * floor(y / 3)
    c = mix(c, "#a4452f", ink(0.5 - abs(Y - 0.5)))
    px = near(x - 0.5, 1)
    s = 0.24 + 0.42 * (1 - (2 * px) ** 2)
    c = mix(c, "#ecdcb8", ink(0.028 - abs(Y - s) / (1 + 2 * abs(px))))
    c = mix(c, "#dba94b", ink(0.05 - abs(Y - s + 0.12) / (1 + 2 * abs(px))))
    c = mix(c, "#ecdcb8", ink(bloom(near(x, 1), Y - 0.24, 0.13, 6, 0.3, 0)))
    c = mix(c, "#a4452f", ink(0.04 - hypot(near(x, 1), Y - 0.24)))
    c = mix(c, "#dba94b", ink(min(0.035 - abs(near(x, 1)), 0.2 - abs(Y - 0.5))))
    c = mix(c, "#ecdcb8", ink(0.035 - hypot(near(x * 6, 1) / 6, Y - 0.9)))
    c = mix(c, "#2f4a63", ink(0.012 - abs(Y - 1.06)))
    c = mix(c, "#2f4a63", ink(min(0.05 - abs(near(x * 5, 1)) / 5, 0.06 - abs(Y - 1.18))))
    c = mix(c, "#2f4a63", ink(0.36 - abs(Y - 1.66)))
    u, v = near(x, 1), Y - 1.66
    r = hypot(u, v)
    a = atan2(v, u)
    c = mix(c, "#9db7bb", ink(min(0.03 - abs(near(r - 0.23 * (a + 3.1416) / 6.28318, 0.23)), 0.25 - r)))
    c = mix(c, "#9db7bb", ink(min(0.034 - abs(v - 0.25 + 0.5 * smoothstep(abs(u), 0.24, 0.5) * step(0, u)), abs(u) - 0.02)))
    c = mix(c, "#dba94b", ink(0.045 - r))
    c = mix(c, "#2f4a63", ink(0.012 - abs(Y - 2.1)))
    k = near(x - 0.125, 0.25)
    d, e = leaf(k + 0.09, Y - 2.6, -0.95, 0.26, 0.05)
    c = mix(c, "#5f7446", ink(d))
    d, e = leaf(k + 0.09, Y - 2.52, 0.95, 0.26, 0.05)
    c = mix(c, "#7f9058", ink(d))
    c = mix(c, "#5f7446", ink(0.02 - abs(Y - 2.56)))
    c = mix(c, "#a4452f", ink(0.045 - hypot(near(x, 0.25), Y - 2.36)))
    c = mix(c, "#a4452f", ink(0.045 - hypot(near(x, 0.25), Y - 2.77)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=633)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=634)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=635), amount=0.04, freq=4, seed=636)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=637).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0027, tile_size=0.6, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
