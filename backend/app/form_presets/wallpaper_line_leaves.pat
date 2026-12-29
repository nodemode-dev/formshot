# Line drawing leaf wallpaper, 70 cm across: single ink lines draw leafy sprays over loose cut-out blobs in blush, ochre and sage
aged = 0.3   # yellowed and faded
tooth = 0.5   # grain of the paper
@helper
def ink(d):                                  # edge of a printed shape: d above 0 is inside
    return smoothstep(d, -0.8 * texel, 0.8 * texel)
@helper
def near(d, n):                              # the short way round
    return d - n * round(d / n)
@helper
def oval(px, py, a, l, w):                   # ellipse round 0, 0, half length l, half width w
    u, v = px * cos(a) + py * sin(a), py * cos(a) - px * sin(a)
    return (1 - hypot(u / l, v / w)) * min(l, w)
@helper
def frond(px, py, a, l, w, b):               # leaf along angle a that bows sideways by b: above 0 inside; and the place across it
    u, v = (px * cos(a) + py * sin(a)) / l, py * cos(a) - px * sin(a)
    v -= 4 * b * u * u
    return 5.2 * w * u * max(1 - u, 0) ** 0.75 - abs(v) - 0.3 * max(0, abs(u - 0.5) - 0.5), v
blobs = [
    (0.22, 0.25, 0.2, 0.15, 0.1, "#dba08a"), (0.72, 0.2, 1.1, 0.16, 0.11, "#d9b875"), (0.5, 0.6, 0.5, 0.17, 0.12, "#a9b7a2"), (0.05, 0.72, 1.4, 0.13, 0.1, "#d9b875"),
    (0.82, 0.8, 0.1, 0.15, 0.11, "#dba08a")]
sprays = [
    (0.223, 0.318, -2.15, 0.126, 0.022, -0.012), (0.237, 0.267, -0.45, 0.119, 0.022, 0.012), (0.251, 0.217, -2.15, 0.111, 0.022, -0.012),
    (0.265, 0.166, -0.45, 0.104, 0.022, 0.012), (0.279, 0.115, -2.15, 0.096, 0.022, -0.012), (0.282, 0.105, -1.3, 0.1, 0.02, 0), (0.2, 0.4, -1.3, 0.316, -0.003, 0),
    (0.674, 0.284, -2.75, 0.126, 0.022, -0.012), (0.658, 0.237, -1.05, 0.119, 0.022, 0.012), (0.642, 0.19, -2.75, 0.111, 0.022, -0.012),
    (0.626, 0.143, -1.05, 0.104, 0.022, 0.012), (0.61, 0.097, -2.75, 0.096, 0.022, -0.012), (0.607, 0.087, -1.9, 0.1, 0.02, 0), (0.7, 0.36, -1.9, 0.298, -0.003, 0),
    (0.48, 0.696, -2.3, 0.126, 0.022, -0.012), (0.487, 0.643, -0.6, 0.119, 0.022, 0.012), (0.493, 0.591, -2.3, 0.111, 0.022, -0.012),
    (0.499, 0.539, -0.6, 0.104, 0.022, 0.012), (0.506, 0.486, -2.3, 0.096, 0.022, -0.012), (0.507, 0.476, -1.45, 0.1, 0.02, 0), (0.47, 0.78, -1.45, 0.316, -0.003, 0),
    (0.91, 0.873, -2.05, 0.126, 0.022, -0.012), (0.928, 0.825, -0.35, 0.119, 0.022, 0.012), (0.947, 0.778, -2.05, 0.111, 0.022, -0.012),
    (0.965, 0.73, -0.35, 0.104, 0.022, 0.012), (0.984, 0.682, -2.05, 0.096, 0.022, -0.012), (0.988, 0.673, -1.2, 0.1, 0.02, 0), (0.88, 0.95, -1.2, 0.307, -0.003, 0),
    (0.003, 0.827, -2.65, 0.126, 0.022, -0.012), (-0.011, 0.767, -0.95, 0.116, 0.022, 0.012), (-0.025, 0.706, -2.65, 0.106, 0.022, -0.012),
    (-0.039, 0.646, -0.95, 0.096, 0.022, 0.012), (-0.041, 0.637, -1.8, 0.1, 0.02, 0), (0.02, 0.9, -1.8, 0.279, -0.003, 0)]
@pixel(units=1, out="color")
def drawn(x, y):
    c = "#efeae0"
    for X, Y, A, L, W, K in blobs:
        px, py = near(x - X, 1), near(y - Y, 1)
        a = atan2(py, px)
        c = mix(c, K, ink(oval(px, py, A, L, W) + 0.012 * sin(3 * a + 20 * X) + 0.008 * sin(5 * a + 9 * Y)))
    for X, Y, A, L, W, B in sprays:
        d, v = frond(near(x - X, 1) , near(y - Y, 1), A, L, abs(W), B)
        if W < 0:
            c = mix(c, "#2d2e33", ink(min(d + 0.001, 0.0022 - abs(v))))
        else:
            c = mix(c, "#2d2e33", ink(0.0016 + 0.0006 * noise(x, y, 0.03, 0.03, 7) - abs(d)))
            c = mix(c, "#2d2e33", ink(min(d, 0.0013 - abs(v)) - step(rnd(floor(X * 90), 1, 9), 0.4)))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=464)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=465)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=466), amount=0.04, freq=4, seed=467)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=468).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0029, tile_size=0.7, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.75 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
