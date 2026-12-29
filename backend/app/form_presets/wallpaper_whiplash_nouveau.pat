# Art Nouveau whiplash wallpaper, 60 cm across: long whip-like curves that rise, part and curl, with drooping buds, gold on peacock green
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
def petal(px, py, a, l, w):                  # round petal from 0, 0 along angle a, widest at two thirds
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    if u < 0 or u > 1:
        return -abs(v) - 0.5 * l * max(-u, u - 1) - 0.002
    return 2.6 * w * u ** 0.8 * (1 - u) ** 0.5 - abs(v)
whips = [
    (0.5, 1, 0.458, 0.874, 0.011), (0.458, 0.874, 0.397, 0.787, 0.01), (0.397, 0.787, 0.325, 0.728, 0.01), (0.325, 0.728, 0.251, 0.684, 0.009),
    (0.251, 0.684, 0.183, 0.643, 0.009), (0.183, 0.643, 0.13, 0.594, 0.008), (0.13, 0.594, 0.1, 0.523, 0.008), (0.1, 0.523, 0.1, 0.42, 0.007),
    (0.1, 0.42, 0.125, 0.372, 0.007), (0.125, 0.372, 0.171, 0.356, 0.006), (0.171, 0.356, 0.212, 0.372, 0.006), (0.212, 0.372, 0.228, 0.407, 0.005),
    (0.228, 0.407, 0.218, 0.438, 0.005), (0.218, 0.438, 0.194, 0.452, 0.004), (0.194, 0.452, 0.172, 0.446, 0.004), (0.172, 0.446, 0.163, 0.43, 0.003),
    (0.5, 0.98, 0.487, 0.837, 0.009), (0.487, 0.837, 0.455, 0.726, 0.008), (0.455, 0.726, 0.412, 0.637, 0.008), (0.412, 0.637, 0.367, 0.56, 0.007),
    (0.367, 0.56, 0.329, 0.487, 0.007), (0.329, 0.487, 0.306, 0.409, 0.006), (0.306, 0.409, 0.307, 0.316, 0.006), (0.307, 0.316, 0.34, 0.2, 0.005),
    (0.34, 0.2, 0.366, 0.155, 0.005), (0.366, 0.155, 0.411, 0.144, 0.004), (0.411, 0.144, 0.445, 0.166, 0.004), (0.445, 0.166, 0.451, 0.201, 0.004),
    (0.451, 0.201, 0.433, 0.225, 0.003), (0.433, 0.225, 0.409, 0.227, 0.003), (0.409, 0.227, 0.395, 0.214, 0.002), (0.5, 0.95, 0.433, 0.939, 0.008),
    (0.433, 0.939, 0.362, 0.943, 0.007), (0.362, 0.943, 0.287, 0.952, 0.007), (0.287, 0.952, 0.213, 0.956, 0.006), (0.213, 0.956, 0.138, 0.945, 0.005),
    (0.138, 0.945, 0.067, 0.91, 0.005), (0.067, 0.91, 0, 0.84, 0.004), (0.1, 0.42, 0.1, 0.323, 0.006), (0.1, 0.323, 0.083, 0.245, 0.005), (0.083, 0.245, 0.057, 0.177, 0.005),
    (0.057, 0.177, 0.03, 0.112, 0.005), (0.03, 0.112, 0.009, 0.039, 0.004), (0.009, 0.039, 0, -0.05, 0.004)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = mix("#1f4a45", "#2b5c52", 0.5 + 0.5 * cos(6.28318 * x))
    px = abs(near(x - 0.5, 1))
    q = 0.5 - px
    for X, Y, X1, Y1, W in whips:
        d, t = line(near(q - X, 9), near(y - Y, 1), 0, 0, X1 - X, Y1 - Y)
        c = mix(c, "#d6b765", ink(W - d))

    for X, Y, A, L, W in ((0.41, 0.2, 1.3, 0.13, 0.028), (0.2, 0.42, 1.2, 0.12, 0.026), (0, 0.8, -1.57, 0.12, 0.022)):
        d = petal(q - X, near(y - Y, 1), A, L, W)
        c = mix(c, "#e9d9a6", ink(d + 0.003))
        c = mix(c, "#b4553f", ink(d))
        c = mix(c, "#e08a5a", ink(petal(q - X, near(y - Y, 1), A, 0.8 * L, 0.45 * W)))
    d, v = leaf(q - 0.5, near(y - 0.96, 1), -1.57, 0.3, 0.035)
    c = mix(c, "#7fa07c", ink(d))
    c = mix(c, "#d6b765", ink(min(d, 0.003 - abs(v))))
    c = mix(c, "#d6b765", ink(0.003 - abs(d)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=57)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=58)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=59), amount=0.04, freq=4, seed=60)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=61).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0027, tile_size=0.6, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
