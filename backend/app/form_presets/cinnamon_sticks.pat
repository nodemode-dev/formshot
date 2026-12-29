# Cinnamon sticks, 16 cm across: rolled bark quills lying across each other, double scrolls, thin papery layers
bark = 0.5         # roughness of the bark
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t s")
def quills(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(1):
                q = 373 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                w = 0.2 + 0.05 * rnd(u, v, q + 5)
                b2 = b + 0.02 * sin(a * 4 + 6 * rnd(u, v, q + 6))
                e = min(1.55 + 0.05 * sin(b * 60) - abs(a), w - abs(b2))
                if e > 0:
                    c = b2 / w * 2
                    f = c - sign(c)
                    t = smoothstep(abs(c), 0.14, 0.04)
                    s = sign(b2)
                    h = 0.06 + 0.56 * z + 0.24 * sqrt(max(1 - f * f, 0)) - 0.06 * t + 0.1 * (rnd(u, v, q + 7) - 0.5) * a
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = quills()
r    = tile_random(p.id, seed=383).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=393)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=403)
g    = fbm(freq=50, octaves=4, gain=0.8, seed=413)
@pixel(units=5, out="line_")
def lines_(x, y):
    return 0.5 + 0.35 * sin(p.b * 95 + 3 * sin(p.a * 2 + p.id)) + 0.15 * sin(p.b * 210 + p.a * 3)
ln   = lines_()
col  = ramp(0.35 * r + 0.3 * soft + 0.2 * g + 0.25 * ln, [(0.15, "#74391c"), (0.5, "#a35c2f"), (0.9, "#cd8a50")])
material(relief=0.06, tile_size=0.16, base=surface(albedo=(mix(col, "#472b1c", max(p.height.smoothstep(0.14, 0.02), p.t * 0.75))) * (1 - 0.4 * vary * tile_random(p.id, seed=423).value),
    roughness=0.75 + 0.12 * fine, height=(p.height + 0.04 * bark * ln + 0.03 * bark * g) * (0.4 + 1.2 * depth)))
