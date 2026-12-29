# Huckaback towelling, 5 cm across: pairs of raised floats that stand upright and lie flat by turns, with a red border thread, absorbent bleached linen
fluff = 0.3       # soft fibres over the threads
fcol = [1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2]
pal = ["#ddd6c6", "#e6e0d2", "#a8413c"]
@helper
def lifted(i, j):
    p, q = i % 6, j % 6
    r = 0
    if (floor(i / 6) + floor(j / 6)) % 2 == 0:
        r = (p == 1 or p == 3) or (q % 2 == 1 and p % 2 == 0 and q < 5 and p < 5 and q == 9)
    else:
        r = 1 - (q == 1 or q == 3)
    if p == 5 or q == 5:
        r = (i + j) % 2
    return r
@pixel(units=48, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.44, 0.44
    up = lifted(i, j)
    warp_ = (up > 0.5 and abs(a) < ra) or abs(b) >= rb
    c, l, r0, n0, n1, e = a, b, ra, lifted(i, j - 1), lifted(i, j + 1), up
    if not warp_:
        c, l, r0, n0, n1, e = b, a, rb, 1 - lifted(i - 1, j), 1 - lifted(i + 1, j), 1 - up
    low = n0
    if l > 0:
        low = n1
    dip = 0.55 * (1 - low) * 4 * l * l
    t = sqrt(max(1 - (c / r0) ** 2, 0)) * (1 - dip) * (0.55 + 0.45 * e)
    on = abs(c) < r0
    col = pal[fcol[j % 48]]
    me, tw = 1 + 48 + j % 48, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 48, y
    p, q = u - 6 * floor(u / 6), v - 6 * floor(v / 6)
    if (floor(u / 6) + floor(v / 6)) % 2 == 0:
        t = t * (0.45 + 0.75 * (warp_ and n0 + n1 > 1.5))
    else:
        t = t * (0.45 + 0.75 * ((1 - warp_) * (n0 + n1 > 1.5)))
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(240, 30), octaves=3, gain=0.8, seed=703), aniso_noise(scale=(30, 240), octaves=3, gain=0.8, seed=758), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=436)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=616)
r    = tile_random(w.id, seed=310).value
body = w.color * (0.36 + 0.55 * w.height + 0.25 * fib + 0.12 * w.twist + 0.14 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix("#8d8677", body, w.open)
material(relief=0.009, tile_size=0.05, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
