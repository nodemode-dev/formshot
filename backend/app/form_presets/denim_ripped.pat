# Ripped denim, 50 cm across: torn openings crossed by loose white weft threads, worn pale round the edge, light blue
torn = 0.4         # how open the holes are
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=846), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=57), w.across)
soft = fbm(freq=3, octaves=7, gain=0.64, seed=666)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=204)
r    = tile_random(w.id, seed=37).value
blue = mix("#40669c", "#86abd6", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
rips = [(24, 20, 17, 5), (70, 34, 22, 7), (30, 62, 20, 6.5), (80, 78, 15, 4.5), (48, 88, 9, 2.5), (4, 44, 8, 3)]
@pixel(units=100, out="hole wear thread shade")
def rip(x, y):
    hole, th, sh = -9, 0, 0
    for k, (cx, cy, hw, hh) in enumerate(rips):
        px, py = x - cx, y - cy
        px, py = px - 100 * round(px / 100), py - 100 * round(py / 100)
        d = (1 - hypot(px / hw, py / hh)) * hh + 0.9 * noise(x, y, 2, 5, 50 + k) + 0.5 * noise(x, y, 0.7, 2, 60)
        hole = max(hole, d)
    for k in range(3):
        sag = 0.7 * noise(x, y, 26, 5, 80 + k)
        v = (y + sag) / 0.8 + 0.33 * k
        j = floor(v)
        on = rnd(j % 125, k, 90) > 0.42
        w_ = 0.2 + 0.2 * rnd(j % 125, k, 91)
        t = on * sqrt(max(1 - ((v - j - 0.5) / w_) ** 2, 0)) * (0.7 + 0.1 * k)
        th = max(th, t)
    return hole, smoothstep(hole, -5, 0), th, 0.5 + 0.5 * noise(x, y, 0.5, 0.3, 95)
p    = rip()
gone = p.hole.smoothstep(0, 0.35 + 0.5 * torn)
yarn = mix("#c4c0b5", "#f0ede4", p.shade)
inside = mix(mix("#57504a", "#6e655c", soft), yarn, p.thread.smoothstep(0.1, 0.5))
body = mix(mix(cloth, white, p.wear * 0.75), inside, gone)
material(relief=0.012, tile_size=0.5, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=mix(0.72 + 0.1 * w.height + 0.05 * fine + 0.1 * soft, 0.1 + 0.6 * p.thread, gone)))
