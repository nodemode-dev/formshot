# Red onion rings, 22 cm across: raw onion cut in rings, purple skins, white flesh, loose hoops nested and scattered
purple = 0.6       # depth of the purple
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id a b t s")
def hoops(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 4, j % 4
            for k in range(2):
                q = 548 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                sz = 0.4 + 0.42 * rnd(u, v, q + 5)
                d = hypot(a, b * (1 + 0.3 * rnd(u, v, q + 6)))
                l = (sz - d) / 0.105
                n = floor(l)
                f = l - n
                if d < sz and n < 1 + floor(3 * rnd(u, v, q + 7)) and d > 0.05 and f > 0.06 and f < 0.94:
                    t = f
                    s = abs(f - 0.5) * 2
                    h = 0.1 + 0.62 * z + 0.05 * n + 0.12 * sqrt(1 - s ** 4) + 0.14 * (rnd(u, v, q + 8) - 0.5) * a
                if h > best:
                    best, me, pa, pb = h, 1 + u + 4 * v + 16 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = hoops()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=558)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=568)
on   = p.height.smoothstep(0.02, 0.1)
skin = p.t.smoothstep(0.3, 0.08)
col  = mix(mix("#e5d3dc", "#f0eaec", 0.6 * soft + 0.4 * fine), "#7d2a5e", (skin * (0.4 + purple) + 0.3 * p.t.smoothstep(0.75, 0.95) * purple).clamp())
board = mix("#a9845c", "#c9a67b", aniso_noise(scale=(5, 170), octaves=4, gain=0.7, seed=578))
material(relief=0.05, tile_size=0.22, base=surface(albedo=(mix(board * (1 - 0.45 * on.blur(0.01)), col, on)) * (1 - 0.4 * vary * tile_random(p.id, seed=588).value),
    roughness=mix(0.7, 0.2 + 0.12 * fine, on), height=(p.height + 0.006 * fine) * (0.4 + 1.2 * depth)))
