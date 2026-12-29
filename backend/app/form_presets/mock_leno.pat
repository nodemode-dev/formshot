# Mock leno, 6 cm across: threads drawn together in groups of four with square holes between, airy white cotton blind cloth
fluff = 0.3       # soft fibres over the threads
squeeze = 0.35    # size of the holes (0.05 to 0.7)
pal = ["#e9e4d8", "#ded8c8"]
@helper
def lifted(i, j):
    p, q = i % 4, j % 4
    if (floor(i / 4) + floor(j / 4)) % 2 == 0:
        r = (p == 1 or p == 2) or (q == 0 or q == 3) and 0
        if q == 0 or q == 3:
            r = 1 - (p == 0 or p == 3) * 1
    else:
        r = (p == 0 or p == 3) * (q == 1 or q == 2)
    return r
@pixel(units=48, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    q, k = u / 4, v / 4
    q, k = q - floor(q) - 0.5, k - floor(k) - 0.5
    gx, gy = squeeze, squeeze
    q, k = q * (1 + gx), k * (1 + gy)
    i, j = floor(u / 4) * 4 + floor((q + 0.5) * 4), floor(v / 4) * 4 + floor((k + 0.5) * 4)
    a, b = (q + 0.5) * 4 - floor((q + 0.5) * 4) - 0.5, (k + 0.5) * 4 - floor((k + 0.5) * 4) - 0.5
    a, b = a + 9 * (abs(q) > 0.5), b + 9 * (abs(k) > 0.5)
    ra, rb = 0.5, 0.5
    up = lifted(i, j)
    warp_ = (up > 0.5 and abs(a) < ra) or abs(b) >= rb
    c, l, r0, n0, n1, e = a, b, ra, lifted(i, j - 1), lifted(i, j + 1), up
    if not warp_:
        c, l, r0, n0, n1, e = b, a, rb, 1 - lifted(i - 1, j), 1 - lifted(i + 1, j), 1 - up
    low = n0
    if l > 0:
        low = n1
    dip = 0.5 * (1 - low) * 4 * min(l * l, 0.25)
    t = sqrt(max(1 - (c / r0) ** 2, 0)) * (1 - dip) * (0.55 + 0.45 * e)
    on = abs(c) < r0
    col = pal[1]
    me, tw = 1 + 48 + j % 48, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 48, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(240, 30), octaves=3, gain=0.8, seed=460), aniso_noise(scale=(30, 240), octaves=3, gain=0.8, seed=288), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=597)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=307)
r    = tile_random(w.id, seed=51).value
body = w.color * (0.4 + 0.45 * w.height + 0.25 * fib + 0.15 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#8a867c", body, w.open)
material(relief=0.004, tile_size=0.06, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz, opacity=w.open))
