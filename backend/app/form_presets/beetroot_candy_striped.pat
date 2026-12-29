# Candy-striped beetroot, 24 cm across: thin raw slices with pink and white rings like targets, translucent, overlapping
rings_ = 0.6       # strength of the pink rings
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id a b t")
def targets(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 4, j % 4
            for k in range(2):
                q = 599 + 20 * k
                dx, dy = x - i - 0.5 - 0.6 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.6 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                an2 = atan2(b, a)
                sz = 0.62 + 0.12 * rnd(u, v, q + 5) + 0.025 * sin(an2 * 2 + 6 * rnd(u, v, q + 6)) + 0.012 * sin(an2 * 5)
                d = hypot(a, b) / sz
                if d < 1:
                    t = d
                    h = 0.1 + 0.74 * z + 0.04 * smoothstep(d, 1, 0.96) + 0.1 * (rnd(u, v, q + 7) - 0.5) * a
                if h > best:
                    best, me, pa, pb = h, 1 + u + 4 * v + 16 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = targets()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=610)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=617)
@pixel(units=4, out="ring")
def bands(x, y):
    d = p.t + 0.02 * noise(x, y, 0.12, 0.12, 626)
    n = 5 + floor(3 * rnd(p.id, 1, 634))
    return smoothstep(0.5 + 0.5 * cos(6.2832 * (d ** 0.85) * n), 0.3, 0.75)
b    = bands()
ray  = fbm(freq=40, octaves=4, gain=0.75, seed=645)
white = mix("#eedfe0", "#f0ebe8", fine)
pink = mix("#b81f55", "#dd5c84", 0.6 * soft + 0.4 * ray)
col  = mix(white, pink, b.ring * (0.4 + rings_).clamp())
material(relief=0.022, tile_size=0.24, base=surface(albedo=(mix("#5c1431", mix(col, "#a04a55", p.t.smoothstep(0.95, 0.98)), p.height.smoothstep(0, 0.06))) * (1 - 0.4 * vary * tile_random(p.id, seed=652).value),
    roughness=0.22 + 0.15 * fine, height=(p.height + 0.012 * (1 - b.ring) + 0.006 * ray) * (0.4 + 1.2 * depth)))
