# Jacquard meander, 30 cm across: running key bands and stepped blocks in bright satin on matt ground, one colour of deep teal with cream
fluff = 0.12       # soft fibres over the threads
pal = ["#1d4650", "#dfd2b4", "#4f8088"]
K = [1, 1, 1, 1, 1, 1, 1, 0, 1, 0, 0, 0, 0, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 0, 0, 1, 0, 1, 0, 1, 1, 1, 1, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    v = j % 32
    if v < 14:
        k = K[floor(v / 2) * 8 + floor((i + 0 * j) % 16 / 2)]
    elif v == 17 or v == 30:
        k = 1
    elif v > 18 and v < 29:
        k = 2 * ((floor((i + 2 * floor((v - 19) / 2)) / 4)) % 2)
        if k == 2 and v > 22 and v < 25:
            k = 1
    f = (k > 0)
    up = (i + j) % 2
    c, me, tw = b, 128 + 1 + j, x
    if up == 1 and f == 0:
        c, me, tw = a, 1 + i, y
    t = sqrt(max(1 - (c / 0.54) ** 2, 0)) * 0.62
    if f > 0:
        l = (x + 2.5 * (j % 2)) / 5
        l = l - floor(l) - 0.5
        t = sqrt(max(1 - (b / 0.56) ** 2, 0)) * (1 - 1.6 * l * l)
        me = 700 + j + 13 * k
    return pal[k], t, me, 1 - up * (1 - f), 0.5 + 0.5 * sin(6.2832 * (2 * tw + c)), f
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=157), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=250), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=42)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=457)
r    = tile_random(w.id, seed=730).value
body = w.color * (0.52 + 0.3 * w.height + 0.2 * fib + 0.08 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.0035, tile_size=0.3, base=surface(albedo=body, roughness=0.5 + 0.15 * fib + 0.1 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz))
