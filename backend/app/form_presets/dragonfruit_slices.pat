# Dragon fruit slices, 24 cm across: white flesh peppered with tiny black seeds, shocking pink rind with green scale tips
seeds_ = 0.6       # number of seeds
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=3, out="height id a b t s")
def slices(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 3, j % 3
            for k in range(2):
                q = 674 + 20 * k
                dx, dy = x - i - 0.5 - 0.55 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.55 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                an2 = atan2(b, a)
                tip = max(0, cos(an2 * 5 + 5 * rnd(u, v, q + 5))) ** 6
                sz = 0.62 + 0.13 * tip + 0.015 * sin(an2 * 3)
                d = hypot(a, b * 1.08)
                if d < sz:
                    t = smoothstep(d, 0.565, 0.58)
                    s = tip * smoothstep(d, 0.64, 0.7)
                    h = 0.1 + 0.72 * z + 0.05 * smoothstep(d, sz, sz - 0.05) + 0.1 * (rnd(u, v, q + 6) - 0.5) * a
                if h > best:
                    best, me, pa, pb = h, 1 + u + 3 * v + 9 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = slices()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=685)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=692)
sd   = scatter(count=int(700 + 3200 * seeds_), size=0.0046, scale=(0.55, 1), value=(0.7, 1), seed=701)
on   = sd.height.smoothstep(0.1, 0.35) * (1 - p.t)
flesh = mix("#dedbd6", "#f0efeb", 0.5 * soft + 0.3 * fine + 0.2)
rind = mix(mix("#c01f66", "#e4568f", soft), "#8fae4a", p.s)
material(relief=0.03, tile_size=0.24, base=surface(albedo=(mix("#6d1540", mix(mix(flesh, "#25211f", on), rind, p.t), p.height.smoothstep(0, 0.05))) * (1 - 0.4 * vary * tile_random(p.id, seed=709).value),
    roughness=0.18 + 0.12 * soft + 0.2 * p.t, height=(p.height + 0.012 * sd.height * (1 - p.t) + 0.006 * fine) * (0.4 + 1.2 * depth)))
