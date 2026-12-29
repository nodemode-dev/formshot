# Baltic sash, 14 cm across: narrow belts with red wool stars and crosses lifted over a white linen ground, green and gold rails
fluff = 0.35       # soft fibres over the threads
pal = ["#ece6d8", "#ad2230", "#3f6b43", "#d9a636"]
@pixel(units=96, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    u = i % 48
    if u >= 9 and u < 39:
        p, q = floor((u - 9) / 2), floor(j / 2) % 16
        p, q = abs(p - 7), abs(q - 7.5)
        m = p + q
        r = floor(j / 32) % 3
        if r == 0:
            k = (abs(m - 7.5) < 0.6 or m < 5 and abs(p - q) < 1.2 or m < 1.2)
        elif r == 1:
            k = (abs(p - q) < 1 or p > 5 and q < 3 or q > 5 and p < 2)
        else:
            k = (floor(m) % 3 == 0)
        f = k
    else:
        k = 2
        if u == 4 or u == 5 or u == 42 or u == 43:
            k = 3
        if u == 0 or u == 47:
            k = 1
        f = 2
    up = (i + j) % 2
    c, me, tw = b, 96 + 1 + j, x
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
fib  = mix(aniso_noise(scale=(480, 30), octaves=3, gain=0.8, seed=113), aniso_noise(scale=(30, 480), octaves=3, gain=0.8, seed=24), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=674)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=866)
r    = tile_random(w.id, seed=781).value
body = w.color * (0.5 + 0.34 * w.height + 0.2 * fib + 0.06 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
gap_ = waves(shape="sine", freq=(2, 0), phase=0.125).smoothstep(0.99, 1)
body = body * (1 - 0.65 * gap_)
material(relief=0.006, tile_size=0.14, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz))
