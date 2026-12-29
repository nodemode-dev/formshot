# Cavalry twill, 4 cm across: steep double diagonal ribs with a narrow groove after each pair, hard-wearing drab wool
fluff = 0.3       # soft fibres over the threads
pal = ["#a8966f", "#7f6f4d"]
@helper
def lifted(i, j):
    k = (2 * i + j) % 16
    return 1 - (k == 0 or k == 1 or k == 8 or k == 10)
@pixel(units=64, out="color height id side twist open")
def cloth(x, y):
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
    col = pal[1]
    me, tw = 1 + 64 + j % 64, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 64, y
    k = (2 * u + v) / 16
    k = (k - floor(k)) * 16
    g = sqrt(max(1 - ((k - 5) / 3.1) ** 2, 0))
    if k > 8.4:
        g = sqrt(max(1 - ((k - 11.7) / 3.1) ** 2, 0))
    t = 0.3 * t + 0.7 * g
    col = col * (0.55 + 0.45 * g)
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(320, 30), octaves=3, gain=0.8, seed=156), aniso_noise(scale=(30, 320), octaves=3, gain=0.8, seed=470), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=730)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=323)
r    = tile_random(w.id, seed=603).value
body = w.color * (0.55 + 0.35 * w.height + 0.2 * fib + 0.08 * w.twist + 0.1 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.0055, tile_size=0.04, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
