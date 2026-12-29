# Pebble weave, 16 cm across: bands of hooked spirals on a ground of alternating dots, between plain warp stripes, black, white, red and green alpaca
fluff = 0.35       # soft fibres over the threads
pal = ["#2a282b", "#ece5d6", "#a3282f", "#3f7a4a", "#d9912e"]
P = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 1, 1, 0, 1, 0, 1, 1, 1, 1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 0, 0, 0, 0, 1, 0, 1, 1, 0, 1, 0, 1, 1, 1, 1, 1, 1, 0, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1]
@pixel(units=96, out="color height id side twist open")
def cloth(x, y):
    i = floor(x)
    v = y / 2 + 0.5 * (i % 2)
    j = floor(v)
    a, b = x - i - 0.5, v - j - 0.5
    k, on = 0, 1
    u = i % 48
    if u >= 8 and u < 40:
        n, m = floor((u - 8) / 2), j % 24
        if n < 2 or n > 13:
            k = (j + n) % 2
        else:
            p, q = n - 2, floor(m / 1) % 24
            q = floor(q / 1) % 12
            if m >= 12:
                p, q = 11 - p, 11 - q
            s = P[q * 12 + p]
            k = s
            if s == 0 and (n + m) % 4 == 0 and p % 2 == 0:
                k = 1
            if s == 1 and (n + m) % 4 == 2 and p % 2 == 1:
                k = 0
    else:
        k = 2
        if u == 3 or u == 4 or u == 43 or u == 44:
            k = 4
        if u == 7 or u == 40:
            k = 3
    t = sqrt(max(1 - (a / 0.56) ** 2, 0)) * (0.3 + 0.7 * sqrt(max(1 - (b / 0.54) ** 2, 0)))
    g = 1
    return pal[k], t * g * on, (1 + i + 200 * (j % 97)) * on, 0, 0.5 + 0.5 * sin(6.2832 * (y / 2 + a)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(480, 30), octaves=3, gain=0.8, seed=458), aniso_noise(scale=(30, 480), octaves=3, gain=0.8, seed=837), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=446)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=728)
r    = tile_random(w.id, seed=654).value
body = w.color * (0.5 + 0.42 * w.height + 0.2 * fib + 0.08 * w.twist + 0.14 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.005, tile_size=0.16, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
