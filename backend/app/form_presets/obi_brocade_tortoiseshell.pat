# Tortoiseshell brocade, 24 cm across: gold outlined hexagons with a small flower in each, vermilion and ink silk for a stiff sash
fluff = 0.1       # soft fibres over the threads
pal = ["#b03a26", "#e9c674", "#27304a", "#efe6d4"]
@pixel(units=112, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    u, v = (i + 0.5) / 28, (j + 0.5) / 16
    best, bx, by, who = 9, 0, 0, 0
    for q in range(2):
        cx, cy = floor(u + 0.5 - 0.5 * q) + 0.5 * q, floor(v + 0.5 - 0.5 * q) + 0.5 * q
        dx, dy = (u - cx) * 1.75, v - cy
        d = max(abs(dy), abs(dx) * 0.866 + abs(dy) * 0.5)
        if d < best:
            best, bx, by, who = d, dx, dy, q
    r, t_ = hypot(bx, by), atan2(by, bx)
    k = 2 * who
    if best > 0.42 or best > 0.31 and best < 0.36:
        k = 1
    elif r < 0.17 + 0.07 * cos(6 * t_):
        k = 3
        if r < 0.07:
            k = 1
    f = (k == 1 or k == 3)
    up = (i + j) % 2
    c, me, tw = b, 112 + 1 + j, x
    if up == 1 and f == 0:
        c, me, tw = a, 1 + i, y
    t = sqrt(max(1 - (c / 0.54) ** 2, 0)) * 0.62
    if f > 0:
        l = (x + 2.0 * (j % 2)) / 4
        l = l - floor(l) - 0.5
        t = sqrt(max(1 - (b / 0.56) ** 2, 0)) * (1 - 1.6 * l * l)
        me = 700 + j + 13 * k
    return pal[k], t, me, 1 - up * (1 - f), 0.5 + 0.5 * sin(6.2832 * (2 * tw + c)), f * (k == 1)
w    = cloth()
fib  = mix(aniso_noise(scale=(560, 30), octaves=3, gain=0.8, seed=81), aniso_noise(scale=(30, 560), octaves=3, gain=0.8, seed=680), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=646)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=203)
r    = tile_random(w.id, seed=478).value
body = w.color * (0.52 + 0.3 * w.height + 0.2 * fib + 0.08 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.0035, tile_size=0.24, base=surface(albedo=body, roughness=mix(0.5 + 0.15 * fuzz, 0.3 + 0.15 * fib, w.open), height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz, metallic=(w.open * (w.height > 0.05)).threshold(0.5)))
