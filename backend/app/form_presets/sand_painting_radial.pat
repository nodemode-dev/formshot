# Coloured sand circles, 80 cm across: round patterns poured in coloured sand, rings of petals, scallops and dots in raised grainy lines, saffron, blue, green and white
blown = 0.25       # sand scattered over the lines
@pixel(units=1, out="c z")
def pour(x, y):
    x += 0.0012 * noise(x, y, 0.02, 0.02, 2271)
    px, py = x - 0.5, y - 0.5
    r, a = hypot(px, py), atan2(py, px) / 6.2832
    c, d = 0, 9
    if r > 0.485:
        qx, qy = 0.5 - abs(px), 0.5 - abs(py)
        q, b = hypot(qx, qy), atan2(qy, qx) / 6.2832
        c = 6
        e = 0.12 + 0.02 * cos(b * 6.2832 * 8)
        if q < e:
            c = 2
        if q < 0.07:
            c = 4
        d = min(r - 0.485, min(abs(q - e), abs(q - 0.07)))
        return c, d
    k = 0
    b0, b1, n = 0, 0.05, 8
    if r > 0.05:
        k, b0, b1, n = 1, 0.05, 0.13, 12
    if r > 0.13:
        k, b0, b1, n = 2, 0.13, 0.17, 24
    if r > 0.17:
        k, b0, b1, n = 3, 0.17, 0.29, 16
    if r > 0.29:
        k, b0, b1, n = 4, 0.29, 0.335, 48
    if r > 0.335:
        k, b0, b1, n = 5, 0.335, 0.44, 32
    if r > 0.44:
        k, b0, b1, n = 6, 0.44, 0.485, 64
    t = (r - b0) / (b1 - b0)
    s = a * n
    i = floor(s)
    f = abs(s - i - 0.5) * 2
    d = min(r - b0, b1 - r) + 9 * (k == 0) * (r < 0.03)
    wd = 3.1416 * r / n
    if k == 0:
        c = 1
    elif k == 1 or k == 3 or k == 5:
        w = sqrt(max(1 - t ** 1.6, 0))
        g = (w - f)
        c = 2 + (k == 3) * 1 + (k == 5) * 3
        if g > 0:
            c = 5 - (k == 3) * 5 + (k == 5) * (0 - 2)
            if g > 0.38:
                c = 1 + (i % 2) * 3
            d = min(d, abs(g - 0.38) * wd)
        d = min(d, abs(g) * wd)
    elif k == 2 or k == 4:
        q = hypot(f * wd, r - (b0 + b1) / 2)
        c = 4 - 4 * (k == 4)
        if q < 0.4 * (b1 - b0):
            c = 1 + 4 * (k == 4)
        d = min(d, abs(q - 0.4 * (b1 - b0)))
    else:
        c = (i % 2) * 5 + (1 - i % 2) * 4
        d = min(d, (1 - f) * wd)
    return c, d
p    = pour()
gn   = worley(scale=300, seed=2272)
gr   = tile_random(gn.id, seed=2273).value
fine = fbm(freq=50, octaves=5, gain=0.8, seed=2274)
ln   = (0.0042 - p.z + 0.002 * (gr - 0.5)).smoothstep(0, 0.0015)
hue  = ramp(p.c / 7, [(0, "#2f62a8"), (0.0714, "#e8a02c"), (0.2143, "#a82c34"), (0.357, "#3f8a58"), (0.5, "#ecdca8"), (0.643, "#d8603a"), (0.786, "#6f4a86")], interpolation="constant")
sp   = scatter(count=int(100 + 5000 * blown), size=0.0022, scale=(0.4, 1), seed=2275)
sm   = sp.height.smoothstep(0.1, 0.3)
stray = ramp(tile_random(sp.id, seed=2276).value, [(0, "#ecdca8"), (0.3, "#e8a02c"), (0.55, "#2f62a8"), (0.8, "#a82c34")], interpolation="constant")
col  = mix(mix(hue, "#efe9da", ln), stray, sm * 0.9) * (0.72 + 0.45 * gr)
material(relief=.008, tile_size=0.8, base=surface(albedo=col, roughness=0.92 - 0.06 * gr, height=0.35 + 0.1 * fine + 0.12 * gr + 0.35 * (0.0055 - p.z).smoothstep(0, 0.005) + 0.08 * sm))
