# Pine bark brocade, 28 cm across: stepped triple diamonds like flakes of pine bark, silver, moss, cream and black silk
fluff = 0.1       # soft fibres over the threads
pal = ["#2b2a2d", "#cfd0d2", "#7f8a4a", "#e8dfc8"]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    best, who = 99, 0
    for q in range(2):
        p, r = abs((i + 32 * q) % 64 - 31.5), abs((j + 16 * q) % 32 - 15.5)
        m = max(p / 2 + r, 0)
        top_ = abs(r - 11)
        d = min(p / 2 + r - 11.5, p / 1.4 + abs(r - 9.5) * 1.2 - 7.5)
        if d < best:
            best, who = d, q
    k = 0
    if best < 0:
        k = 2 + who
    if best < 0.4 and best > -1.6:
        k = 1
    if best < -4.4 and best > -6:
        k = 0
    if best < -8:
        k = 1
    f = (k > 0)
    up = (i + j) % 2
    c, me, tw = b, 128 + 1 + j, x
    if up == 1 and f == 0:
        c, me, tw = a, 1 + i, y
    t = sqrt(max(1 - (c / 0.54) ** 2, 0)) * 0.62
    if f > 0:
        l = (x + 3.0 * (j % 2)) / 6
        l = l - floor(l) - 0.5
        t = sqrt(max(1 - (b / 0.56) ** 2, 0)) * (1 - 1.6 * l * l)
        me = 700 + j + 13 * k
    return pal[k], t, me, 1 - up * (1 - f), 0.5 + 0.5 * sin(6.2832 * (2 * tw + c)), f * (k == 1)
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=832), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=554), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=740)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=214)
r    = tile_random(w.id, seed=260).value
body = w.color * (0.52 + 0.3 * w.height + 0.2 * fib + 0.08 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.0035, tile_size=0.28, base=surface(albedo=body, roughness=mix(0.5 + 0.15 * fuzz, 0.3 + 0.15 * fib, w.open), height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz, metallic=(w.open * (w.height > 0.05)).threshold(0.5)))
