# Whipcord, 3 cm across: bold rounded cords on a steep slant, each twisted from a dark and a light yarn, green-grey
fluff = 0.3       # soft fibres over the threads
wcol = [0, 1]
pal = ["#7f8a76", "#4e5a4c", "#3c463b"]
@helper
def lifted(i, j):
    k = (3 * i + j) % 12
    return (k > 2)
@pixel(units=48, out="color height id side twist open")
def cloth(x, y):
    x, y = (x + 4.5) % 48, (y + 4.5) % 48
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
    col = pal[2]
    me, tw = 1 + 48 + j % 48, x
    if warp_:
        col, me, tw = pal[wcol[i % 2]], 1 + i % 48, y
    k = (3 * u + v) / 12
    k = k - floor(k) - 0.56
    g = sqrt(max(1 - (k / 0.47) ** 2, 0))
    t = 0.22 * t + 0.78 * g
    col = col * (0.45 + 0.6 * g)
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(240, 30), octaves=3, gain=0.8, seed=309), aniso_noise(scale=(30, 240), octaves=3, gain=0.8, seed=379), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=388)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=390)
r    = tile_random(w.id, seed=392).value
body = w.color * (0.6 + 0.3 * w.height + 0.2 * fib + 0.12 * w.twist + 0.1 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.007, tile_size=0.03, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
