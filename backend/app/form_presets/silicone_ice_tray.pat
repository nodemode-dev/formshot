# Silicone ice cube mould, 20 cm across: translucent blue rubber tray of deep square wells with rounded lips, water drops, dusty film
water = 0.4        # water in the wells
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t s")
def wells(x, y):
    q = 518
    ys = y * 6
    j = floor(ys)
    xs = x * 6
    i = floor(xs)
    u, v = i % 6, j % 6
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    e = -box(a, b, 0.4, 0.4, 0.09)
    rim = smoothstep(abs(e), 0.045, 0.0)
    w = smoothstep(e, 0.0, 0.13)
    t = w
    fl = 0.12 + 0.05 * hypot(a, b)
    s = rnd(u, v, q + 1) < water
    h = mix(0.8, fl, w) + 0.12 * rim
    if s > 0.5 and h < 0.45:
        h = 0.45
        s = 1
    else:
        s = 0
    return h, (1 + u + 6 * v) * (h > 0), a, b, t, s
p    = wells()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=528)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=538)
drop = scatter(count=130, size=0.007, scale=(0.2, 1), softness=1, seed=548)
on   = drop.height.smoothstep(0.1, 0.3) * (1 - p.s)
material(relief=0.1, tile_size=0.2, base=surface(albedo=mix(mix(mix("#7fc2de", "#2c7fae", p.t), "#4d9cc4", p.s * 0.6) * (0.9 + 0.15 * soft), "#d9eef5", on * 0.4),
    roughness=mix(mix(0.5 + 0.15 * fine, 0.03, p.s), 0.04, on), height=(p.height + 0.035 * drop.height * (1 - p.s) + 0.004 * fine) * (0.4 + 1.2 * depth)))
