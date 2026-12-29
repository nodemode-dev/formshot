# Paracord cobra weave, 10 cm across: survival bracelet bands of square knots in two nylon cords, side bumps and slanting bars, olive with orange
sheen = 0.4        # shine of the nylon
tone = ["#5f6a3c", "#e07a2c", "#5f6a3c", "#3a3b40", "#e07a2c", "#3a3b40"]
@pixel(units=6, out="height id color weft")
def cobra(x, y):
    x, y = (x + 0.7) % 6, (y + 0.3) % 6
    i = floor(x / 2)
    a = (x - 2 * i - 1) * 0.84
    best, me, col, we = 0, 0, "#26262a", 0
    for n in range(4):
        v = y * 1.3334
        j = floor(v) + n - 1
        s = 1 - 2 * (j % 2)
        c = tone[2 * i + (j % 2)]
        dy = v - j - 0.5
        f = (dy - 0.42 * s * a * 0.9) / 0.56
        if abs(f) < 1 and abs(a) < 0.62:
            h = 0.42 + 0.44 * sqrt(1 - f * f) * (0.75 + 0.25 * (1 - (a / 0.62) ** 2)) - 0.12 * dy * 1.0
            if h > best:
                best, me, col, we = h, 1 + j % 8 + 8 * i, c, a * 9 + 5 * f
        e = hypot((a - 0.6 * s) / 0.27, (dy - 0.12) / 0.68)
        if e < 1:
            h = 0.4 + 0.45 * sqrt(1 - e * e)
            if h > best:
                best, me, col, we = h, 40 + j % 8 + 8 * i, c, dy * 9 + 4 * (a - 0.6 * s)
    return best, me, col, we
k    = cobra()
gap  = k.id == 0
@pixel(units=6, out="out")
def sheath(x, y):
    w = k.weft(x, y)
    return 0.5 + 0.5 * sin(3.6 * w + 9 * (x + y)) * sin(3.6 * w - 11 * (x - y))
mesh_ = sheath()
r    = tile_random(k.id, seed=1221).value
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=1222)
col  = k.color * (0.55 + 0.35 * mesh_ + 0.2 * fuzz + 0.1 * r) * (0.35 + 0.7 * k.height.smoothstep(0.1, 0.85))
material(relief=0.09, tile_size=0.1, base=surface(albedo=mix(col, "#232226", gap), roughness=0.72 - 0.35 * sheen + 0.15 * fuzz, height=k.height + 0.02 * mesh_ * (1 - gap)))
