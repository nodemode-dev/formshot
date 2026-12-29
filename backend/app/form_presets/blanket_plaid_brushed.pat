# Brushed blanket plaid, 1 m across: one huge check with soft hairy edges, moss, oxblood and cream on camel, thick wool throw
fluff = 0.85       # soft fibres over the threads
thr = [0, 1, 2, 3]
tre = [0, 1, 2, 3]
tie = [1, 1, 0, 0, 0, 1, 1, 0, 0, 0, 1, 1, 1, 0, 0, 1]
wcol = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
fcol = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 1, 1, 1, 1, 1, 1, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
pal = ["#b98f5c", "#5d2226", "#ece2cc", "#5a6140"]
@helper
def lifted(i, j):
    return tie[tre[j % 4] * 4 + thr[i % 4]]
@pixel(units=128, out="color height id side twist open")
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
    col = pal[fcol[j % 128]]
    me, tw = 1 + 128 + j % 128, x
    if warp_:
        col, me, tw = pal[wcol[i % 128]], 1 + i % 128, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(640, 30), octaves=3, gain=0.8, seed=451), aniso_noise(scale=(30, 640), octaves=3, gain=0.8, seed=837), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=116)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=466)
r    = tile_random(w.id, seed=291).value
body = w.color * (0.55 + 0.24 * w.height + 0.26 * fib + 0.06 * w.twist + 0.12 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
hair = scratches(count=2600, length=(0.01, 0.035), width=0.0012, angle=90, angle_spread=60, curve=1.0, seed=211)
body = mix(warp(body, amount=0.012, freq=64, octaves=4, seed=212), "#e9dfca", hair * 0.28)
material(relief=0.012, tile_size=1, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=0.3 * w.height + 0.5 * fluff * fuzz + 0.35 * hair + 0.2 * soft))
