# Honeycomb packing paper, 20 cm across: brown kraft slit and stretched into rows of open eyes, little tilted struts, springy
stretch_ = 0.6     # how far it is pulled open
depth = 0.5        # depth of the relief
@pixel(units=1, out="height id a b t")
def eyes(x, y):
    q = 701
    ys = y * 9
    j = floor(ys)
    xs = x * 9
    i = floor(xs)
    u, v = i % 9, j % 9
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    yy = b
    s = cos(6.2832 * a)
    w = (0.16 + 0.17 * stretch_) * (0.5 + 0.5 * s)
    e = abs(yy) - w * 1.0
    yn = 0.5 - abs(yy)
    sg = 1 if yy > 0 else -1
    wn = (0.16 + 0.17 * stretch_) * (0.5 - 0.5 * s)
    sp = max(1 - wn - w, 0.05)
    f = clamp((abs(yy) - w) / max(1 - w - wn, 0.05), 0, 1)
    on = smoothstep(e, -0.01, 0.015) * smoothstep(1 - abs(yy) - wn, -0.01, 0.015)
    nk = abs(sin(6.2832 * a))
    t = on
    h = on * (0.35 + 0.5 * nk * (0.5 + 0.5 * sg * sin(6.2832 * a)) + 0.2 * (1 - nk))
    return h, (1 + u + 9 * v) * (h > 0), a, b, t
p    = eyes()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=709)
fine = fbm(freq=110, octaves=4, gain=0.9, seed=720)
fib  = scratches(count=3000, length=(0.004, 0.016), width=0.0009, angle_spread=180, curve=0.5, seed=727)
material(relief=0.05, tile_size=0.2, base=surface(albedo=mix(mix("#3e2a18", "#573b22", soft), mix("#9c7345", "#cfa876", 0.45 * fine + 0.25 * soft + 0.35 * p.height) , p.t),
    roughness=0.86 + 0.08 * fine, height=(p.height + 0.012 * (fine + fib) * p.t) * (0.4 + 1.2 * depth)))
