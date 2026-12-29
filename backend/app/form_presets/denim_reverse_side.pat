# Denim, inside of the cloth, 3.5 cm across: thick pale weft floats with small blue flecks of warp between, the soft back of jeans
fluff = 0.55       # soft fibres over the threads
thr = [0, 1, 2, 3]
tre = [0, 1, 2, 3]
tie = [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]
wcol = [0, 1]
pal = ["#3b5179", "#566d95", "#e1ded4"]
@helper
def lifted(i, j):
    return tie[tre[j % 4] * 4 + thr[i % 4]]
@pixel(units=40, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.5 * (1 + 0.35 * noise(i * 7.3 % 40, y, 1, 9, 324)), 0.6 * (1 + 0.35 * noise(x, j * 5.7 % 40, 9, 1, 495))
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
    col = pal[2]
    me, tw = 1 + 40 + j % 40, x
    if warp_:
        col, me, tw = pal[wcol[i % 2]], 1 + i % 40, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(200, 30), octaves=3, gain=0.8, seed=854), aniso_noise(scale=(30, 200), octaves=3, gain=0.8, seed=337), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=273)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=376)
r    = tile_random(w.id, seed=720).value
body = w.color * (0.5 + 0.34 * w.height + 0.3 * fib + 0.1 * w.twist + 0.16 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.0045, tile_size=0.035, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
