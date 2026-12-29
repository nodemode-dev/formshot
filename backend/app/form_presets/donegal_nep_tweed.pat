# Flecked nep tweed, 14 cm across: charcoal and oat twill scattered with thick bright wool knots in red, blue, gold and green
fluff = 0.75       # soft fibres over the threads
thr = [0, 1, 2, 3]
tre = [0, 1, 2, 3]
tie = [1, 1, 0, 0, 0, 1, 1, 0, 0, 0, 1, 1, 1, 0, 0, 1]
pal = ["#a39a8a", "#4b4a4c"]
@helper
def lifted(i, j):
    return tie[tre[j % 4] * 4 + thr[i % 4]]
@pixel(units=72, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.54 * (1 + 0.35 * noise(i * 7.3 % 72, y, 1, 9, 123)), 0.54 * (1 + 0.35 * noise(x, j * 5.7 % 72, 9, 1, 470))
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
    me, tw = 1 + 72 + j % 72, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 72, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(360, 30), octaves=3, gain=0.8, seed=757), aniso_noise(scale=(30, 360), octaves=3, gain=0.8, seed=105), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=244)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=702)
r    = tile_random(w.id, seed=871).value
nep  = worley(scale=30, jitter=1.0, bend=0.5, seed=611)
spot = (nep.id > 0.74) * nep.f1.smoothstep(0.42, 0.2)
kind = tile_random(nep.id, seed=612).value
fleck = ramp(kind, [(0.00, "#c23b2e"), (0.17, "#e8dcc0"), (0.33, "#d9a02c"), (0.50, "#2f6f9e"), (0.67, "#5b8a3c"), (0.83, "#d9743a")], interpolation="constant")
body = w.color * (0.5 + 0.3 * w.height + 0.25 * fib + 0.12 * w.twist + 0.15 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
body = mix(body, fleck * (0.65 + 0.5 * fuzz), spot)
material(relief=0.007, tile_size=0.14, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + (0.03 + 0.3 * fluff) * fuzz + 0.4 * spot))
