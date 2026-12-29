# French curl marbling, 30 cm across: rows of tight snail curls twisted into combed ink, navy, pale blue, gold and brick red
twist = 0.6        # turns of each curl
@pixel(units=1, out="t")
def pull(x, y):
    n = 5
    px, py = 0, 0
    qx, qy = x, y
    for m in range(3):
        for k in range(3):
            j = floor(y * n) + k - 1
            i = floor(x * n - 0.5 * (j % 2)) + m - 1
            cx, cy = (i + 0.5 + 0.5 * (j % 2)) / n, (j + 0.5) / n
            px, py = x - cx, y - cy
            r = hypot(px, py) * n / 0.56
            if r < 1:
                an = (2 + 7.5 * twist) * (1 - r) ** 1.5
                qx = cx + px * cos(an) - py * sin(an)
                qy = cy + py * cos(an) + px * sin(an)
    a = abs(qx * 14 - floor(qx * 14) - 0.5) * 2
    s = 0.05 * (1 - 2 * a ** 0.6)
    t = (qy + s + 0.012 * noise(x, y, 0.2, 0.2, 2122)) * 10
    return t - floor(t)
m    = pull()
fine = fbm(freq=110, octaves=4, gain=0.9, seed=2100)
vein = warp(m.t, amount=0.0025, freq=40, octaves=3, seed=2101)
col  = ramp(vein, [(0, "#22335c"), (0.24, "#a8c4d4"), (0.38, "#efe6d2"), (0.46, "#a83c2c"), (0.62, "#d8a440"), (0.7, "#efe6d2"), (0.76, "#22335c"), (0.9, "#5f88b0")], interpolation="constant")
material(relief=0.0005, tile_size=0.3, base=surface(albedo=col * (0.86 + 0.22 * fine), roughness=0.44 + 0.14 * fine, height=0.5 + 0.35 * fine))
