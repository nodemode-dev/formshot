# Brush bristles, 5 cm across: rows of nylon tufts seen end on, white and blue filaments splaying out of round holes, clear plastic base
splay = 0.4        # how far the bristles spread
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t")
def tufts(x, y):
    q = 439
    ys = y * 6
    j = floor(ys)
    xs = x * 5 - 0.5 * (j % 2)
    i = floor(xs)
    u, v = i % 5, j % 6
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    s = rnd(u, v, q + 1) * 6
    g = 0.052
    sp = 0.33 + 0.12 * splay
    jj = floor(b / g)
    best = 0
    for k in range(3):
        jr = floor(b / (g * 0.866)) + k - 1
        ii = floor(a / g - 0.5 * (jr % 2))
        r1, r2 = rnd(ii + 40, jr + 40, q + 3 * u + 17 * v), rnd(ii + 40, jr + 40, q + 7 + 3 * u + 17 * v)
        cx, cy = (ii + 0.5 + 0.5 * (jr % 2)) * g, (jr + 0.5) * g * 0.866
        cx += 0.4 * g * (r1 - 0.5)
        cy += 0.4 * g * (r2 - 0.5)
        rr = hypot(cx, cy)
        dd = hypot(a - cx, b - cy) / (0.03)
        if dd < 1 and rr < sp:
            hh = 0.62 + 0.22 * r1 - 0.45 * (rr / sp) ** 3 + 0.12 * sqrt(1 - dd * dd)
            if hh > h:
                h, t = hh, 1 + r2
    return h, (1 + u + 5 * v) * (h > 0), a, b, t
p    = tufts()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=450)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=457)
on   = p.t.clamp()
alt  = tile_random(p.id, seed=466).value
fil  = mix("#e6e8e6", "#3f86c4", (alt - 0.55).smoothstep(0, 0.01))
base_ = mix("#a9d3df", "#cde8ee", soft)
material(relief=0.07, tile_size=0.05, base=surface(albedo=(mix(base_ * 0.6, fil * (0.5 + 0.55 * p.height) * (0.9 + 0.1 * fine), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=474).value),
    roughness=mix(0.15, 0.4, on), height=(p.height) * (0.4 + 1.2 * depth)))
