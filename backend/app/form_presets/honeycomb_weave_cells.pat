# Honeycomb weave, 12 cm across: thick white wefts that curve round oval cells of fine plain weave in coral and slate, the threads bend like waves
fluff = 0.3       # soft fibres over the threads
fcol = [1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
pal = ["#d9b9a4", "#efe8d8", "#c96f55", "#5c7180"]
@helper
def lifted(i, j):
    f = j % 24
    odd = (f >= 12)
    k = f % 12
    r = (i + j) % 2
    if k < 2:
        r = (i % 2 == k)
    elif abs(i % 24 - 12) < 6 and odd or abs(i % 24 - 12) >= 6 and not odd:
        r = (i + j) % 2
    else:
        r = (i % 2) * (k % 4 == 3) + (k % 4 == 1) * (1 - i % 2)
    return r
@pixel(units=48, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    s = cos(6.2832 * x / 24)
    v = y + 2.1 * s * cos(6.2832 * y / 24)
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
    dip = 0.4 * (1 - low) * 4 * l * l
    t = sqrt(max(1 - (c / r0) ** 2, 0)) * (1 - dip) * (0.55 + 0.45 * e)
    on = abs(c) < r0
    col = pal[fcol[j % 24]]
    me, tw = 1 + 48 + j % 48, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 48, y
    k = v - 12 * floor(v / 12)
    if k < 2:
        fat = sqrt(max(1 - ((k - 1) / 1.02) ** 2, 0))
        t = 0.45 + 0.55 * fat
        col = "#efe8d8"
        on = 1
        me = 200 + floor(v / 12) % 4
        tw = x * 0.7
        warp_ = 0
        c = k - 1
    else:
        t = 0.62 * t
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(240, 30), octaves=3, gain=0.8, seed=118), aniso_noise(scale=(30, 240), octaves=3, gain=0.8, seed=135), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=578)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=414)
r    = tile_random(w.id, seed=395).value
body = w.color * (0.42 + 0.45 * w.height + 0.22 * fib + 0.15 * w.twist + 0.1 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.014, tile_size=0.12, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
