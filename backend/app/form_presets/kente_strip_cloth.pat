# Kente strips, 50 cm across: narrow woven strips sewn edge to edge, blocks of steps, zigzags and hourglasses in gold, green, red and black between striped cloth
fluff = 0.3       # soft fibres over the threads
pal = ["#e0a526", "#1f7a45", "#b8292c", "#232326", "#eadfc2"]
ty_ = [0, 1, 2, 3, 4, 2, 0, 5, 1, 5, 3, 0, 2, 0, 4, 1]
@pixel(units=128, out="color height id side twist open")
def cloth(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    k, f = 0, 0
    s, r = floor(i / 32), floor(j / 32)
    ty = ty_[(r + 2 * (s % 2)) % 4 * 4 + s]
    u, v = i % 32, j % 32
    p, q = abs(u - 15.5), abs(v - 15.5)
    m = floor(u / 4) % 4
    k = 0
    if m == 1:
        k = 1
    if u % 16 == 9 or u % 16 == 10:
        k = 2
    if u % 16 == 14:
        k = 3
    if v > 3 and v < 28 and ty != 5:
        f = 1
        if ty == 0:
            k = 3 * ((floor(p / 4) + floor(q / 4)) % 2)
        elif ty == 1:
            k = 1 + (floor((p + q) / 5) % 3)
            k = k * (k < 3)
        elif ty == 2:
            k = 2 * (p > q) + 0
            if abs(p - q) < 2.5:
                k = 4
        elif ty == 3:
            k = 3 - 3 * (floor((v + abs(u % 16 - 7.5)) / 4) % 2)
        else:
            k = 1
            if max(floor(p / 3) + floor(q / 2.4), 0) < 5:
                k = 0
            if p < 3 and q < 5:
                k = 2
    if u == 0 or u == 31:
        k = 3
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
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=20), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=563), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=191)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=586)
r    = tile_random(w.id, seed=856).value
body = w.color * (0.52 + 0.3 * w.height + 0.2 * fib + 0.08 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
gap_ = waves(shape="sine", freq=(4, 0), phase=0.125).smoothstep(0.985, 1)
body = body * (1 - 0.6 * gap_)
material(relief=0.005, tile_size=0.5, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz))
