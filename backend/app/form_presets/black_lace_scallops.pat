# Black lace over rose, 18 cm across: fine black net with dense leaves and five-petal blooms between scalloped borders, laid over blush satin
fluff = 0.3        # soft fibres round the threads
@helper
def cord(d, r):
    return sqrt(max(1 - (d / r) ** 2, 0))
@helper
def hexd(x, y):
    # distance to the wall of a hexagon net, one mesh wide = 1, tall step 0.875
    u, v = x, y / 0.875
    best, two = 9, 9
    for k in range(-1, 2):
        j = floor(v) + k
        off = 0.5 * (j % 2)
        i = floor(x - off)
        for m in range(2):
            d = hypot(x - i - m - off, (v - j) * 0.866)
            if d < best:
                best, two = d, best
            elif d < two:
                two = d
    return (two - best) * 0.5
@pixel(units=42, out="height side id twist")
def lace_(x, y):
    t = 0.3 * cord(hexd(x, y), 0.13)
    X, Y = x / 21, y / 21
    f, line_ = 0, 0
    vv = Y + 0.4 - floor(Y + 0.4)
    arc = 0.13 + 0.06 * abs(sin(3.1416 * 3 * X))
    if vv < arc:
        f = 1
        q = abs(sin(3.1416 * 3 * X))
        h_ = hypot((3 * X - floor(3 * X) - 0.5) / 3, vv - 0.07)
        if h_ < 0.055 and h_ > 0.03:
            f = 0
    line_ = smoothstep(abs(vv - arc), 0.016, 0.008)
    for k in range(2):
        px, py = X - 0.5 * k, vv - 0.42 - 0.28 * k
        px = px - round(px)
        a = atan2(py, px) + 0.6 * k
        r = hypot(px, py)
        pe = 0.115 + 0.045 * cos(5 * a) - r
        f = max(f, pe > 0 and r > 0.028)
        line_ = max(line_, smoothstep(abs(pe), 0.012, 0.005))
        for s in range(2):
            n = 0.35 + 2.5 * s + 3.4 * k
            u, v = (px - 0.21 * cos(n)) * cos(n) + (py - 0.17 * sin(n)) * sin(n), (py - 0.17 * sin(n)) * cos(n) - (px - 0.21 * cos(n)) * sin(n)
            le = 0.045 * (1 - (u / 0.11) ** 2) - abs(v)
            f = max(f, le > 0 and abs(v) > 0.006)
            line_ = max(line_, (abs(u) < 0.11) * smoothstep(abs(le), 0.01, 0.004))
    b = y * 2 - floor(y * 2) - 0.5
    if f > 0:
        t = max(t, 0.42 + 0.12 * cord(b, 0.5))
    t = max(t, 0.95 * line_)
    return t, 1, 1 + f + 2 * (line_ > 0.4), 0.5 + 0.5 * sin(6.2832 * 2 * (x + y))
w    = lace_()
fuzz = fbm(freq=128, octaves=4, gain=1.0, seed=395)
fib  = mix(aniso_noise(scale=(180, 40), octaves=2, gain=0.7, seed=527), aniso_noise(scale=(40, 180), octaves=3, gain=0.8, seed=408), w.side)
r    = tile_random(w.id, seed=834).value
on   = (w.height + 0.05 * fluff * (fuzz - 0.5)).smoothstep(0.03, 0.09)
yarn = mix("#1f1d21", "#5c565e", (0.02 + 0.55 * w.height + 0.32 * fib + 0.16 * w.twist + 0.08 * r).clamp()) * (0.9 + 0.2 * fuzz)
sheen = warp(waves(shape="sine", freq=(2, 1)), amount=0.12, freq=2, octaves=2, seed=711)
under = mix("#b9847c", "#e4b9ae", 0.7 * sheen + 0.3 * aniso_noise(scale=(20, 480), octaves=2, seed=712))
body = mix(under, yarn, on)

material(relief=0.003, tile_size=0.18, base=surface(albedo=body, roughness=mix(0.38, 0.7, on), height=(0.9 * w.height + 0.05 * fib + 0.08 * fluff * fuzz) * on))
