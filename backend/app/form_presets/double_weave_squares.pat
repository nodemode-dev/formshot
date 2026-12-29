# Double weave blocks, 20 cm across: two plain cloths in charcoal and yellow that trade places in nested squares, puffed like pockets
fluff = 0.3       # soft fibres over the threads
P = [1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1]
pal = ["#3a3b3f", "#dda92f"]
@helper
def lifted(i, j):
    return (i + j) % 2
@pixel(units=80, out="color height id side twist open")
def cloth(x, y):
    x, y = (x + 4.5) % 80, (y + 4.5) % 80
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.54, 0.54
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
    col = pal[0]
    me, tw = 1 + 80 + j % 80, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 80, y
    p, q = floor(u / 8) % 10, floor(v / 8) % 10
    k = P[q * 10 + p]
    col = pal[k]
    m = min(0.5 - abs(u / 8 - floor(u / 8) - 0.5), 0.5 - abs(v / 8 - floor(v / 8) - 0.5))
    t = 0.4 * t + 0.6 * (0.45 + 0.5 * k) * (0.6 + 0.4 * smoothstep(m, 0, 0.3))
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(400, 30), octaves=3, gain=0.8, seed=461), aniso_noise(scale=(30, 400), octaves=3, gain=0.8, seed=288), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=157)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=472)
r    = tile_random(w.id, seed=182).value
body = w.color * (0.5 + 0.3 * w.height + 0.25 * fib + 0.12 * w.twist + 0.15 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.011, tile_size=0.2, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
