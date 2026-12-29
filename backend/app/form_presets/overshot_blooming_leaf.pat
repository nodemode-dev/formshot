# Overshot coverlet, blooming leaf, 30 cm across: four curved leaves round a small cross, gold and moss green wool on ecru linen
fluff = 0.5       # soft fibres over the threads
thr = [0, 1, 2, 1, 2, 1, 2, 3, 2, 3, 0, 3, 0, 3, 0, 3, 0, 1, 0, 1, 0, 1, 0, 1, 2, 1, 2, 1, 2, 1, 2, 3, 2, 3, 0, 3, 0, 3, 0, 1, 0, 1, 2, 1, 2, 3, 0, 3, 0, 1, 0, 3, 2, 3, 2, 1, 2, 1, 0, 1, 0, 3, 0, 3, 2, 3, 2, 3, 2, 1, 2, 1, 2, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 3, 0, 3, 0, 3, 2, 3, 2, 3, 2, 1, 2, 1]
tre = [0, 1, 2, 1, 2, 1, 2, 3, 2, 3, 0, 3, 0, 3, 0, 3, 0, 1, 0, 1, 0, 1, 0, 1, 2, 1, 2, 1, 2, 1, 2, 3, 2, 3, 0, 3, 0, 3, 0, 1, 0, 1, 2, 1, 2, 3, 0, 3, 0, 1, 0, 3, 2, 3, 2, 1, 2, 1, 0, 1, 0, 3, 0, 3, 2, 3, 2, 3, 2, 1, 2, 1, 2, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 3, 0, 3, 0, 3, 2, 3, 2, 3, 2, 1, 2, 1]
tie = [0, 0, 1, 1, 1, 0, 0, 1, 1, 1, 0, 0, 0, 1, 1, 0]
fcol = [1, 2]
pal = ["#e2d9c0", "#b98a2e", "#55652f"]
@helper
def lifted(i, j):
    return tie[tre[j % 96] * 4 + thr[i % 96]]
@pixel(units=96, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.5, 0.6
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
    col = pal[fcol[j % 2]]
    me, tw = 1 + 96 + j % 96, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 96, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(480, 30), octaves=3, gain=0.8, seed=177), aniso_noise(scale=(30, 480), octaves=3, gain=0.8, seed=252), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=263)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=155)
r    = tile_random(w.id, seed=362).value
body = w.color * (0.5 + 0.3 * w.height + 0.25 * fib + 0.12 * w.twist + 0.15 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.008, tile_size=0.3, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
