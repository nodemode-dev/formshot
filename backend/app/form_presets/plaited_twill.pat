# Plaited twill, 12 cm across: twill ribbons that seem to pass over and under each other on the slant like a plaited mat, chestnut and wheat
fluff = 0.3       # soft fibres over the threads
pal = ["#d8b676", "#7a4325"]
@helper
def lifted(i, j):
    p, q = (i + j) % 16, (i - j) % 16
    k = (floor(p / 8) + floor(q / 8)) % 2
    r = ((i - j) % 4 > 0)
    if k == 1:
        r = ((i + j) % 4 == 0)
    return r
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
    p, q = (u + v) / 8, (u - v) / 8
    m = min(0.5 - abs(p - floor(p) - 0.5), 0.5 - abs(q - floor(q) - 0.5))
    t = t * 0.55 + 0.45 * smoothstep(m, 0, 0.25)
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(320, 30), octaves=3, gain=0.8, seed=589), aniso_noise(scale=(30, 320), octaves=3, gain=0.8, seed=84), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=462)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=840)
r    = tile_random(w.id, seed=778).value
body = w.color * (0.5 + 0.3 * w.height + 0.25 * fib + 0.12 * w.twist + 0.15 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.008, tile_size=0.12, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
