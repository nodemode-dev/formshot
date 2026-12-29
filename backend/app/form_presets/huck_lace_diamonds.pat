# Huck lace, 10 cm across: diamonds of open lacy floats with rows of tiny holes inside a plain dense linen ground, duck-egg blue
fluff = 0.3       # soft fibres over the threads
pal = ["#b4cfcf", "#d3e2df"]
@helper
def lifted(i, j):
    p, q = i % 4, j % 4
    d = abs(floor(i / 4) - 9.5) + abs(floor(j / 4) - 9.5)
    r = (i + j) % 2
    if d < 4.5 or d > 14.5 or d > 7.5 and d < 11.5:
        r = 1 - (q == 1 or q == 2)
        if (floor(i / 4) + floor(j / 4)) % 2 == 0:
            r = (p == 1 or p == 2)
    return r
@pixel(units=80, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    d = abs(floor(x / 4) - 9.5) + abs(floor(y / 4) - 9.5)
    lacy = (d < 4.5 or d > 14.5 or d > 7.5 and d < 11.5)
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    q, k = u / 4, v / 4
    q, k = q - floor(q) - 0.5, k - floor(k) - 0.5
    gx, gy = 0.38 * lacy, 0.38 * lacy
    q, k = q * (1 + gx), k * (1 + gy)
    i, j = floor(u / 4) * 4 + floor((q + 0.5) * 4), floor(v / 4) * 4 + floor((k + 0.5) * 4)
    a, b = (q + 0.5) * 4 - floor((q + 0.5) * 4) - 0.5, (k + 0.5) * 4 - floor((k + 0.5) * 4) - 0.5
    a, b = a + 9 * (abs(q) > 0.5), b + 9 * (abs(k) > 0.5)
    ra, rb = 0.52, 0.52
    up = lifted(i, j)
    warp_ = (up > 0.5 and abs(a) < ra) or abs(b) >= rb
    c, l, r0, n0, n1, e = a, b, ra, lifted(i, j - 1), lifted(i, j + 1), up
    if not warp_:
        c, l, r0, n0, n1, e = b, a, rb, 1 - lifted(i - 1, j), 1 - lifted(i + 1, j), 1 - up
    low = n0
    if l > 0:
        low = n1
    dip = 0.6 * (1 - low) * 4 * min(l * l, 0.25)
    t = sqrt(max(1 - (c / r0) ** 2, 0)) * (1 - dip) * (0.55 + 0.45 * e)
    on = abs(c) < r0
    col = pal[1]
    me, tw = 1 + 80 + j % 80, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 80, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(400, 30), octaves=3, gain=0.8, seed=854), aniso_noise(scale=(30, 400), octaves=3, gain=0.8, seed=337), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=603)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=747)
r    = tile_random(w.id, seed=216).value
body = w.color * (0.4 + 0.5 * w.height + 0.22 * fib + 0.1 * w.twist + 0.1 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#2f4a50", body, w.open)
material(relief=0.008, tile_size=0.1, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
