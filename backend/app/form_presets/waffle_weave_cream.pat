# Waffle weave towel, 10 cm across: square cells with high walls of long floats and a low plain middle, thick soft cream cotton for bath and kitchen
fluff = 0.3       # soft fibres over the threads
deep = 0.85       # depth of the cells
pal = ["#e6dcc6"]
@helper
def lifted(i, j):
    p, q = i % 10, j % 10
    a, b = abs(p - 5), abs(q - 5)
    r = 0
    if a + b > 5 and a > b or a + b == 5 and i % 2 == 0:
        r = 1
    if a + b < 5 and (i + j) % 2 == 0:
        r = 1
    return r
@pixel(units=50, out="color height id side twist open")
def cloth(x, y):
    u, v = x, y * 1
    i, j = floor(u), floor(v)
    a, b = u - i - 0.5, v - j - 0.5
    ra, rb = 0.54, 0.6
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
    col = pal[0]
    me, tw = 1 + 50 + j % 50, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 50, y
    p, q = u / 10 + 0.05, v / 10 + 0.05
    p, q = abs(p - floor(p) - 0.5) * 2, abs(q - floor(q) - 0.5) * 2
    m = max(p, q)
    s = 1.6 - m * 0.6
    t = 0.24 * t + 0.76 * deep * smoothstep(m, 0.25, 0.95) + 0.24 * (1 - deep)
    col = col * (1.06 - 0.3 * deep * (1 - smoothstep(m, 0.2, 0.7)))
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (1.0 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(250, 30), octaves=3, gain=0.8, seed=439), aniso_noise(scale=(30, 250), octaves=3, gain=0.8, seed=395), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=500)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=844)
r    = tile_random(w.id, seed=118).value
body = w.color * (0.52 + 0.4 * w.height + 0.2 * fib + 0.1 * w.twist + 0.08 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.075, tile_size=0.1, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
