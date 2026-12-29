# Axminster scroll carpet, 80 cm across: patterned pub and hotel carpet, gold scrolls with leaves and buds on burgundy, dense woven tufts
trodden = 0.3      # walked flat and dulled
@pixel(units=160, out="height id color")
def weave_(x, y):
    x, y = (x + 20.4) % 160, (y + 20.4) % 160
    i, j = floor(x), floor(y)
    v = floor(j / 80)
    s = 1 - 2 * (v % 2)
    p, q = ((i + 40 * v) % 80 - 39.5) * s, j % 80 - 39.5
    c = "#5f1c28"
    if (i % 8 == 0 and j % 8 == 0) or ((i + 4) % 8 == 0 and (j + 4) % 8 == 0):
        c = "#8f3a40"
    for n in range(2):
        z = 1 - 2 * n
        a, b = p * z + 13, q * z + 3
        r, t = hypot(a, b), atan2(b, a)
        e = (r - 3.1 * t / 1.0) 
        g = abs((e + 200) % 19.478 - 9.739)
        if r < 23 and r > 3 and g < 0.6 + 0.09 * r:
            c = "#c9973f" if g < 0.05 * r + 0.3 else "#2c4a44"
        k = floor(t * 1.9)
        lf = hypot((r - 20.5 - 3 * sin(3 * t)) / 4.2, (t * 1.9 - k - 0.5) * 2.2)
        if r > 15 and r < 27 and lf < 1:
            c = "#3e6a58" if lf > 0.55 else "#d9b56a"
        if r < 4.6:
            c = "#e2c98c" if r > 2 else "#a33b3a"
    u, w = 39.5 - abs(p), 39.5 - abs(q)
    f = hypot(abs(p), 39.5 - abs(q)) - 9 - 2.4 * cos(5 * atan2(39.5 - abs(q), p))
    if f < 0:
        c = "#e2c98c" if f > -2 else "#a33b3a"
        if f < -5:
            c = "#2c4a44"
        if f < -8:
            c = "#e2c98c"
    a, b = x - i - 0.5, y - j - 0.5
    return sqrt(max(1 - 2.6 * (a * a + b * b), 0)), 1 + i + 160 * j, c
k    = weave_()
r    = tile_random(k.id, seed=241).value
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=242)
path = warp(fbm(freq=3, octaves=7, gain=0.62, seed=243), amount=0.05, freq=5, octaves=3, seed=244).smoothstep(0.45, 0.65) * trodden
wool = k.color * (0.6 + 0.2 * k.height + 0.35 * fuzz + 0.15 * r)
material(relief=0.006, tile_size=0.8, base=surface(albedo=mix(wool, "#7d6a5a", 0.4 * path), roughness=0.95 - 0.05 * path, height=(0.6 * k.height + 0.2 * r + 0.2 * fuzz) * (1 - 0.5 * path)))
