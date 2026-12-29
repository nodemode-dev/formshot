# Glitter stripe cloth, 10 cm across: flat gold and copper foil yarns between soft black cotton, party cloth with sparkling thin bands
fluff = 0.12       # soft fibres over the threads
thr = [0, 1]
tre = [0, 1]
tie = [1, 0, 0, 1]
fcol = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 2, 2, 2, 2, 2, 2, 0, 0, 0, 0, 0, 0, 0, 0]
pal = ["#2a292d", "#e8c56c", "#dd9a72"]
@helper
def lifted(i, j):
    return tie[tre[j % 2] * 2 + thr[i % 2]]
@pixel(units=80, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.42, 0.56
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
    col = pal[fcol[j % 40]]
    me, tw = 1 + 80 + j % 80, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 80, y
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(400, 30), octaves=3, gain=0.8, seed=732), aniso_noise(scale=(30, 400), octaves=3, gain=0.8, seed=322), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=821)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=555)
r    = tile_random(w.id, seed=632).value
foil = (w.color.r > 0.3) * w.side * (w.height > 0.08)
spark = white_noise(cells=320, seed=881)
body = w.color * (0.55 + 0.35 * w.height + 0.15 * fib + 0.04 * w.twist + 0.1 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.0035, tile_size=0.1, base=surface(albedo=body, roughness=mix(0.8, 0.16 + 0.35 * spark, foil), height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz, metallic=foil.threshold(0.5)))
