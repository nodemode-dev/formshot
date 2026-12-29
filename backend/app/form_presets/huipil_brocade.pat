# Huipil brocade, 32 cm across: rows of diamonds, zigzags and combs in many bright cottons laid into a deep red ground, highland blouse cloth
fluff = 0.45       # soft fibres over the threads
pal = ["#8f1f2b", "#f0b030", "#2f8f5a", "#e6538a", "#3a5fb0", "#f1e6d2", "#6b3a86", "#e8722c"]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    r, v = floor(j / 32), j % 32
    if v < 20:
        p, q = abs(i % 32 - 15.5), abs(v - 9.5)
        c = floor(i / 32) + r
        m = floor(p / 2) + floor(q)
        if r % 2 == 0:
            if m < 9:
                k = 1 + (floor(m / 2) + c * 2) % 7
            elif m == 10 or m == 11:
                k = 5
        else:
            z = (floor(q) + floor(i / 2)) % 8
            z2 = (floor(q) + 15 - floor(i / 2) % 8 + 1) % 8
            if q < 8 and (z < 2 or z2 < 2):
                k = 1 + (floor(i / 16) * 3 + r) % 7
            elif q < 3 and p < 4:
                k = 5
    elif v > 22 and v < 30:
        w_ = floor(i / 4)
        if v == 23 or v == 29:
            k = 4
        elif (w_ + floor((v - 24) / 2)) % 3 == 0:
            k = 1 + (w_ * 5 + r) % 7
    f = (k > 0)
    up = (i + j) % 2
    c, me, tw = b, 128 + 1 + j, x
    if up == 1 and f == 0:
        c, me, tw = a, 1 + i, y
    t = sqrt(max(1 - (c / 0.54) ** 2, 0)) * 0.62
    if f > 0:
        l = (x + 2.0 * (j % 2)) / 4
        l = l - floor(l) - 0.5
        t = sqrt(max(1 - (b / 0.56) ** 2, 0)) * (1 - 1.6 * l * l)
        me = 700 + j + 13 * k
    return pal[k], t, me, 1 - up * (1 - f), 0.5 + 0.5 * sin(6.2832 * (2 * tw + c)), f
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=60), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=678), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=206)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=148)
r    = tile_random(w.id, seed=691).value
body = w.color * (0.52 + 0.3 * w.height + 0.2 * fib + 0.08 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.007, tile_size=0.32, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz))
