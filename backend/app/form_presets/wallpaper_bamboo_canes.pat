# Bamboo cane wallpaper, 80 cm across: upright bamboo canes with ringed joints and bunches of hanging leaves, brushed on straw paper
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
blades = [
    (0.071, 0.324, 2.121, 0.151, 0.009, "#5b7a4a"), (0.071, 0.324, 1.621, 0.161, 0.013, "#7c9558"), (0.071, 0.324, 1.121, 0.124, 0.011, "#48693f"),
    (0.095, 0.194, 1.021, 0.121, 0.012, "#7c9558"), (0.095, 0.194, 1.521, 0.167, 0.011, "#5b7a4a"), (0.095, 0.194, 2.021, 0.137, 0.01, "#7c9558"),
    (0.238, 0.606, 2.121, 0.139, 0.011, "#5b7a4a"), (0.238, 0.606, 1.621, 0.136, 0.012, "#7c9558"), (0.238, 0.606, 1.121, 0.167, 0.013, "#48693f"),
    (0.262, 0.021, 1.021, 0.15, 0.01, "#48693f"), (0.262, 0.021, 1.521, 0.164, 0.01, "#48693f"), (0.262, 0.021, 2.021, 0.121, 0.01, "#7c9558"),
    (0.405, 0.029, 2.121, 0.125, 0.009, "#5b7a4a"), (0.405, 0.029, 1.621, 0.141, 0.011, "#48693f"), (0.405, 0.029, 1.121, 0.15, 0.01, "#5b7a4a"),
    (0.429, 0.205, 1.021, 0.151, 0.01, "#7c9558"), (0.429, 0.205, 1.521, 0.144, 0.01, "#5b7a4a"), (0.429, 0.205, 2.021, 0.154, 0.012, "#48693f"),
    (0.571, 0.258, 2.121, 0.157, 0.009, "#5b7a4a"), (0.571, 0.258, 1.621, 0.131, 0.01, "#48693f"), (0.571, 0.258, 1.121, 0.161, 0.012, "#5b7a4a"),
    (0.595, 0.27, 1.021, 0.127, 0.009, "#48693f"), (0.595, 0.27, 1.521, 0.143, 0.01, "#48693f"), (0.595, 0.27, 2.021, 0.125, 0.013, "#7c9558"),
    (0.738, 0.278, 2.121, 0.143, 0.012, "#7c9558"), (0.738, 0.278, 1.621, 0.139, 0.012, "#48693f"), (0.738, 0.278, 1.121, 0.144, 0.012, "#7c9558"),
    (0.762, 0.006, 1.021, 0.162, 0.01, "#7c9558"), (0.762, 0.006, 1.521, 0.152, 0.011, "#48693f"), (0.762, 0.006, 2.021, 0.168, 0.012, "#5b7a4a"),
    (0.905, 0.423, 2.121, 0.123, 0.01, "#48693f"), (0.905, 0.423, 1.621, 0.162, 0.01, "#7c9558"), (0.905, 0.423, 1.121, 0.154, 0.011, "#7c9558"),
    (0.929, 0.593, 1.021, 0.122, 0.011, "#48693f"), (0.929, 0.593, 1.521, 0.147, 0.012, "#7c9558"), (0.929, 0.593, 2.021, 0.164, 0.011, "#7c9558")]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#e3d7b4"
    c = mix(c, "#d6c79d", 0.6 * smoothstep(noise(x, y, 0.5, 0.004, 240), 0.1, 0.5))
    i = floor(x * 6)
    f = x * 6 - i - 0.5
    o = rnd(i, 1, 241)
    n = 4 + floor(2 * rnd(i, 2, 241))
    t = y * n + o
    m = t - floor(t)
    w = 0.13 + 0.05 * rnd(i, 3, 241) + 0.03 * smoothstep(abs(m - 0.5), 0.46, 0.5)
    u = f / w
    e = mix("#8c9a4e", "#c4bd6c", rnd(i, 4, 241))
    e = mix(e, "#5d6a34", smoothstep(u, 0.1, 1.0) * 0.8)
    e = mix(e, "#e4dfa2", smoothstep(abs(u + 0.45), 0.25, 0.05) * 0.7)
    c = mix(c, e, ink((w - abs(f)) / 6))
    c = mix(c, "#4b4f2a", ink(min(0.0025 - abs(near(t, 1)) / n, (w - abs(f)) / 6)))
    c = mix(c, "#efe8b4", ink(min(0.002 - abs(near(t - 0.035, 1)) / n, (w - abs(f)) / 6)))
    for X, Y, A, L, W, K in blades:
        d, v = leaf(near(x - X, 1), near(y - Y, 1), A, L, W)
        c = mix(c, K, ink(d))
        c = mix(c, "#c9cf9a", ink(min(d, 0.0009 - abs(v))))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=245)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=246)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=247), amount=0.04, freq=4, seed=248)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=249).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0031, tile_size=0.8, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
