# Brighton honeycomb weave, 12 cm across: hollow diamond cells of two sizes, large ones with a small one at each crossing, edged by raised floats, sand linen
fluff = 0.3       # soft fibres over the threads
pal = ["#d2bf9a", "#c0a87c"]
@helper
def lifted(i, j):
    p, q = (i + j) % 24, (i - j) % 24
    p, q = min(p, 24 - p), min(q, 24 - q)
    r = (i + j) % 2
    if p <= 2 or q <= 2:
        r = (p > q)
    return r
@pixel(units=48, out="color height id side twist open")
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
    me, tw = 1 + 48 + j % 48, x
    if warp_:
        col, me, tw = pal[0], 1 + i % 48, y
    p, q = (u + v) / 24, (u - v) / 24
    p, q = abs(p - floor(p) - 0.5) * 2, abs(q - floor(q) - 0.5) * 2
    wall = max(smoothstep(p, 0.45, 0.8), smoothstep(q, 0.45, 0.8))
    pit = smoothstep(min(p, q), 0.84, 0.97)
    wall = wall * (1 - 0.95 * pit)
    t = 0.34 * t + 0.66 * wall
    col = col * (0.72 + 0.32 * wall)
    return col, t * on, me * on, 1 - warp_, 0.5 + 0.5 * sin(6.2832 * (2 * tw + 1 * c)), on
w    = cloth()
fib  = mix(aniso_noise(scale=(240, 30), octaves=3, gain=0.8, seed=213), aniso_noise(scale=(30, 240), octaves=3, gain=0.8, seed=147), w.side)
fuzz = fbm(freq=120, octaves=5, gain=1.0, seed=29)
soft = fbm(freq=4, octaves=6, gain=0.6, seed=346)
r    = tile_random(w.id, seed=716).value
body = w.color * (0.45 + 0.45 * w.height + 0.2 * fib + 0.1 * w.twist + 0.1 * r) * (0.88 + 0.24 * mix(fuzz, soft, 0.5))
material(relief=0.024, tile_size=0.12, base=surface(albedo=body, roughness=0.86 + 0.08 * fuzz, height=(0.92 - 0.35 * fluff) * w.height + 0.05 * w.twist * w.open + (0.03 + 0.3 * fluff) * fuzz))
