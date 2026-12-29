# Songket brocade, 35 cm across: gold thread floats in stars and stepped diamonds on deep plum silk, festive cloth with a rich metallic shine
fluff = 0.1       # soft fibres over the threads
pal = ["#4a1631", "#e6bd62"]
P = [0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 1, 0, 1, 1, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 0, 1, 1, 1, 1, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 1, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    u, v = i % 32, j % 32
    p, q = abs(u - 15.5), abs(v - 15.5)
    m = p + q
    k = 0
    if abs(m - 16) < 1.6:
        k = 1
    if m < 13:
        k = P[floor(min(v, 31) / 2) * 16 + floor(u / 2)]
    if m > 19.5 and (p > 11.5 and q > 11.5):
        k = 1 - (p > 13.5 and q > 13.5) * (p < 15) * (q < 15)
    f = k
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
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=309), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=49), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=347)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=825)
r    = tile_random(w.id, seed=336).value
body = w.color * (0.52 + 0.3 * w.height + 0.2 * fib + 0.08 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.004, tile_size=0.35, base=surface(albedo=body, roughness=mix(0.45 + 0.15 * fuzz, 0.3 + 0.15 * fib, w.open), height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz, metallic=(w.open * (w.height > 0.05)).threshold(0.5)))
