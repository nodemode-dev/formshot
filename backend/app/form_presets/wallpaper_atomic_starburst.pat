# 1950s atomic wallpaper, 70 cm across: starbursts of needles with balls on the ends, small diamonds and pebbles, mid-century colours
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
bursts = [
    (0.5, 0.5, 0.42, 8, "#2b2d30"), (1.5, 1.5, 0.42, 8, "#2b2d30"), (1.5, 0.45, 0.3, 6, "#c8553a"), (0.5, 1.55, 0.3, 6, "#c8553a"), (1.02, 1, 0.2, 5, "#3f7f85"),
    (0.02, 0.02, 0.2, 5, "#3f7f85")]
pebbles = [
    (1, 0.28, 0.5, 0.13, 0.05, "#e2a63d"), (0.05, 1.3, 2.3, 0.14, 0.05, "#8bb3a6"), (0.98, 1.72, 1.2, 0.13, 0.05, "#e2a63d"), (0, 0.62, -0.4, 0.12, 0.05, "#8bb3a6"),
    (1.88, 1.05, 1, 0.12, 0.045, "#d98d78"), (0.98, 0.64, 2.2, 0.1, 0.04, "#d98d78")]
@pixel(units=2, out="color")
def drawn(x, y):
    c = "#efe6cf"
    for X, Y, A, L, W, K in pebbles:
        c = mix(c, K, ink(oval(near(x - X, 2), near(y - Y, 2), A, L, W)))
    for X, Y, W, N, K in bursts:
        px, py = near(x - X, 2), near(y - Y, 2)
        r, a = hypot(px, py), atan2(py, px)
        s = 3.14159 / N
        m = round(a / s)
        q = r * sin(a - m * s)
        l = W * (0.62 + 0.38 * (m % 2 == 0))
        c = mix(c, K, ink(min(min(0.009 * (1.15 - r / l), 0.004) - abs(q) * 0.7 + 0.002, l - r)))
        c = mix(c, "#e2a63d", ink(min(0.028, 0.03) * (0.6 + 0.4 * (m % 2 == 0)) - hypot(r - l, q)))
        c = mix(c, K, ink(0.05 * W / 0.42 - r))
        c = mix(c, "#efe6cf", ink(0.022 * W / 0.42 - r))
    for X, Y in ((0.5, 1.0), (1.5, 0.98), (0.98, 0.05), (0.02, 0.98)):
        px, py = near(x - X, 2), near(y - Y, 2)
        c = mix(c, "#3f7f85", ink(0.05 - abs(px) * 1.8 - abs(py) * 0.7))
    return c
p    = drawn()
gr   = fbm(freq=120, octaves=5, gain=0.95, seed=145)
felt = fbm(freq=36, octaves=5, gain=0.7, seed=146)
old  = warp(fbm(freq=3, octaves=6, gain=0.6, seed=147), amount=0.04, freq=4, seed=148)
hand = fbm(freq=7, octaves=6, gain=0.66, seed=149).smoothstep(0.5, 0.75)
tint = mix(p.color.blur(0.0006), p.color * "#e2cfa4" + "#0c0a06", aged * (0.35 + 0.65 * old))
material(relief=0.0029, tile_size=0.7, base=surface(albedo=tint * (0.86 + 0.13 * gr + 0.12 * felt), roughness=(0.8 + 0.1 * felt - 0.14 * hand).clamp(0.2, 1), height=tooth * (0.16 * gr + 0.16 * felt) + 0.05 * old))
