# Bleeding madras, 35 cm across: crowded thin and thick lines that never repeat in order, indigo, saffron and madder run into each other
fluff = 0.35       # soft fibres over the threads
thr = [0, 1]
tre = [0, 1]
tie = [1, 0, 0, 1]
wcol = [1, 4, 2, 2, 2, 0, 0, 3, 3, 3, 5, 5, 0, 3, 3, 3, 3, 3, 1, 1, 5, 1, 0, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 1, 4, 4, 5, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 0, 0, 0, 0, 0, 0, 1, 1, 1, 5, 5, 5, 5, 5, 5, 0, 0, 3, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 2, 2, 2, 1, 1, 1, 1, 1, 2, 2, 2, 0, 1, 1, 0, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 3, 3, 3, 3, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 4, 0, 0, 0, 0, 4, 4, 4, 4, 4, 4, 4, 4, 4, 1]
fcol = [2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 2, 2, 0, 2, 2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 4, 4, 4, 4, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 0, 0, 0, 0, 0, 0, 0, 0, 5, 5, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 5, 5, 0, 0, 0, 0, 4, 4, 4, 2, 0, 0, 0, 0, 0, 0, 0]
pal = ["#e9dfc6", "#2d3f68", "#d99a34", "#a23b34", "#6d8f8a", "#1f2a4a"]
@helper
def lifted(i, j):
    return tie[tre[j % 2] * 2 + thr[i % 2]]
@pixel(units=160, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.54 * (1 + 0.3 * noise(i * 7.3 % 160, y, 1, 9, 696)), 0.54 * (1 + 0.3 * noise(x, j * 5.7 % 160, 9, 1, 322))
    up = lifted(i, j)
    warp_ = (up > 0.5 and abs(a) < ra) or abs(b) >= rb
    c, l, r0, n0, n1, e = a, b, ra, lifted(i, j - 1), lifted(i, j + 1), up
    if not warp_:
        c, l, r0, n0, n1, e = b, a, rb, 1 - lifted(i - 1, j), 1 - lifted(i + 1, j), 1 - up
    low = n0
    if l > 0:
        low = n1
    dip = 0.5 * (1 - low) * 4 * l * l
    t = sqrt(max(1 - (c / r0) ** 2, 0)) * (1 - dip) * (0.55 + 0.45 * e)
    on = abs(c) < r0
    col = pal[fcol[j % 160]]
    me, tw = 1 + 160 + j % 160, x
    if warp_:
        col, me, tw = pal[wcol[i % 160]], 1 + i % 160, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(720, 30), octaves=3, gain=0.8, seed=803), aniso_noise(scale=(30, 720), octaves=3, gain=0.8, seed=661), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=94)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=464)
r    = tile_random(w.id, seed=181).value
body = w.color * (0.55 + 0.24 * w.height + 0.26 * fib + 0.06 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix(body, warp(body, amount=0.008, freq=40, octaves=3, seed=77), 0.6)
material(relief=0.003, tile_size=0.35, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
