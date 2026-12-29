# Silk sari border, 40 cm across: peacock blue silk with a wide gold woven border of temple points, diamond chains and lines
fluff = 0.08       # soft fibres over the threads
pal = ["#0f6a78", "#e8c06a", "#a5234c"]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    v = j % 128
    k = 0
    if v >= 40 and v < 56:
        q = abs(i % 16 - 7.5)
        if q < (v - 39) / 2 - 0.5:
            k = 1
    if v >= 56 and v < 112:
        k = 2
        r = v - 56
        if r < 3 or r > 5 and r < 8 or r > 47 and r < 50 or r > 52:
            k = 1
        if r > 10 and r < 45:
            p, q = abs(i % 32 - 15.5), abs(r - 27.5)
            m = p + q
            k = 2 - (m < 17 and m > 13 or m < 10 and m > 4 or p > 13 and q > 12 or m < 2)
    if v < 40:
        p, q = abs((i + 16 * (floor(v / 20) % 2)) % 32 - 15.5), abs(v % 20 - 9.5)
        if p + q < 2.6:
            k = 1
    if v >= 112 and v < 128:
        k = 0
    f = (k == 1)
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
    return pal[k], t, me, 1 - up * (1 - f), 0.5 + 0.5 * sin(6.2832 * (2 * tw + c)), f
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=705), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=648), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=312)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=601)
r    = tile_random(w.id, seed=748).value
body = w.color * (0.52 + 0.3 * w.height + 0.2 * fib + 0.08 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.003, tile_size=0.4, base=surface(albedo=body, roughness=mix(0.34 + 0.12 * fuzz, 0.28 + 0.15 * fib, w.open), height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz, metallic=(w.open * (w.height > 0.05)).threshold(0.5)))
