# Whiskered denim, 70 cm across: fans of pale worn creases as on the lap of old jeans, dark blue between
creases = 0.6      # how pale the creases are
@pixel(units=192, out="height across id")
def twill_(x, y):
    i, j = floor(x), floor(y)
    k = (i + j) % 3
    a, b = x - i - 0.5, y - j - 0.5
    if k == 0:
        return (0.35 + 0.3 * (1 - 4 * b * b)) * (1 - 2 * a * a), 1, 192 + 1 + j
    return (1 - 2.6 * a * a) * (0.8 + 0.2 * (k == 1)), 0, 1 + i
w    = twill_()
yarn_ = mix(aniso_noise(scale=(520, 40), octaves=3, gain=0.9, seed=244), aniso_noise(scale=(60, 520), octaves=2, gain=0.9, seed=458), w.across)
soft = fbm(freq=3, octaves=7, gain=0.64, seed=261)
fine = fbm(freq=128, octaves=4, gain=1.0, seed=264)
r    = tile_random(w.id, seed=155).value
blue = mix("#21335e", "#466199", yarn_.smoothstep(0.2, 0.8)) * (0.86 + 0.28 * r)
white = mix("#aeaca2", "#ecebe4", yarn_)
cloth = mix(blue, white, w.across * 0.55) * (0.7 + 0.36 * w.height)
@pixel(units=100, out="fan")
def lines(x, y):
    best = 0
    for k in range(9):
        side = k % 2
        cx, cy = 50 * side + 4 * rnd(k, 1, 581), 11.1 * k + 5 * rnd(k, 2, 581)
        px, py = x - cx, y - cy
        px, py = px - 100 * round(px / 100), py - 100 * round(py / 100)
        px = px * (1 - 2 * side)
        ln = 34 + 18 * rnd(k, 3, 581)
        bow = py + 0.012 * px * px * (rnd(k, 4, 581) - 0.3) + (rnd(k, 5, 581) - 0.5) * 0.5 * px + 1.6 * noise(x, y, 30, 24, 590)
        t = px / ln
        if t > -0.7 and t < 1:
            best = max(best, smoothstep(abs(bow), 2.2 + 2.4 * rnd(k, 6, 581), 0.1) * smoothstep(t, 1, 0.3) * smoothstep(t, -0.7, 0.1))
    return best
p    = lines()
wear = (p.fan * creases * 1.3 * (0.6 + 0.8 * soft)).clamp()
body = mix(cloth, white * 0.95, wear * 0.8 + 0.12 * soft)
material(relief=0.012, tile_size=0.7, base=surface(albedo=body * (0.86 + 0.28 * fine), roughness=0.78 + 0.14 * yarn_, height=0.12 * w.height + 0.5 * p.fan.blur(0.008) * 0.6 + 0.3 * soft + 0.03 * fine))
