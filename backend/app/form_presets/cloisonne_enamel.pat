# Cloisonne, 15 cm across: brass wires that curl into clouds and flowers, cells of blue, coral, jade and white enamel
@pixel(units=3, out="wire cell")
def wires(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    r, a = hypot(px, py), atan2(py, px)
    wob = 0.012 * noise(x, y, 0.4, 0.4, 2)
    best = 9
    c = 0
    p1 = 0.3 + 0.055 * cos(6 * a) - r + wob
    p2 = 0.18 + 0.04 * cos(6 * a + 3.1416) - r + wob
    p3 = 0.075 - r
    best = min(abs(p1), min(abs(p2), abs(p3)))
    if p3 > 0:
        c = 1
    elif p2 > 0:
        c = 2
    elif p1 > 0:
        c = 3
        s = abs(sin(3 * a + 1.5708)) * r
        best = min(best, s)
    else:
        qx, qy = 0.5 - abs(px), 0.5 - abs(py)
        q, b = hypot(qx, qy), atan2(qy, qx)
        d1 = q - 0.2 - 0.02 * cos(8 * b)
        d2 = q - 0.1
        best = min(best, min(abs(d1), abs(d2)))
        sp = abs((q - 0.23) - 0.05 * sin(b * 8 + 2))
        c = 4
        if d2 < 0:
            c = 6
        elif d1 < 0:
            c = 5
    return smoothstep(best, 0.013, 0.008), c
w    = wires()
bg   = 0.5         # depth of the ground colour
pool = fbm(freq=14, octaves=6, gain=0.62, seed=1)
pit  = scatter(count=300, size=0.003, scale=(0.3, 1), softness=1, seed=2)
n    = w.cell
ena  = ramp(n / 6, [(0, "#1c4f9e"), (0.14, "#f0c040"), (0.3, "#d8503c"), (0.46, "#f2ece0"), (0.62, "#1f5fae"), (0.8, "#2f9a7a"), (0.95, "#d8503c")], interpolation="constant")
ena  = ena * (0.72 + 0.35 * bg + 0.35 * (pool - 0.5))
fine = fbm(freq=80, octaves=3, gain=0.8, seed=3)
g    = w.wire.threshold(0.5)
material(relief=0.0022, tile_size=0.15, base=surface(albedo=mix(mix(ena, "#2a2a30", pit * 0.5), mix("#cfa14e", "#ecd08c", fine), g), metallic=g, roughness=mix(0.09 + 0.08 * pool, 0.24 + 0.1 * fine, g), height=0.45 + 0.4 * w.wire + 0.1 * pool - 0.2 * pit))
