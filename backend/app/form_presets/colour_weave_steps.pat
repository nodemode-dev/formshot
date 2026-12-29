# Step weave, 5 cm across: interlocking stairs of black and white made only by thread order in a twill, sharp optical suiting
fluff = 0.35       # soft fibres over the threads
thr = [0, 1, 2, 3]
tre = [0, 1, 2, 3]
tie = [1, 1, 0, 0, 0, 1, 1, 0, 0, 0, 1, 1, 1, 0, 0, 1]
wcol = [0, 0, 1, 1]
fcol = [0, 0, 1, 1]
pal = ["#e6e3da", "#29292d"]
@helper
def lifted(i, j):
    return tie[tre[j % 4] * 4 + thr[i % 4]]
@pixel(units=32, out="color height id side twist open")
def cloth(x, y):
    x, y = (x + 0.5) % 32, (y + 0.5) % 32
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
    col = pal[fcol[j % 4]]
    me, tw = 1 + 32 + j % 32, x
    if warp_:
        col, me, tw = pal[wcol[i % 4]], 1 + i % 32, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(160, 30), octaves=3, gain=0.8, seed=15), aniso_noise(scale=(30, 160), octaves=3, gain=0.8, seed=562), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=631)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=201)
r    = tile_random(w.id, seed=368).value
body = w.color * (0.5 + 0.3 * w.height + 0.25 * fib + 0.12 * w.twist + 0.15 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.004, tile_size=0.05, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
