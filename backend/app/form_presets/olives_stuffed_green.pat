# Stuffed green olives, 13 cm across: plump olives in oil, red pepper showing in the holes, pale freckles, heaped
oil  = 0.6         # oil on the olives
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t s")
def olives(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(2):
                q = 24 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                e = 1 - (a / 0.66) ** 2 - (b / 0.5) ** 2
                if e > 0:
                    c = hypot(a - 0.36, b * 0.9)
                    on = rnd(u, v, q + 5) > 0.35
                    t = smoothstep(c, 0.17, 0.15) * on
                    s = smoothstep(abs(c - 0.17), 0.05, 0) * on
                    h = 0.08 + 0.42 * z + 0.48 * sqrt(e) - 0.05 * t - 0.03 * s
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = olives()
r    = tile_random(p.id, seed=35).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=42)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=51)
dot  = scatter(count=1600, size=0.004, scale=(0.2, 1), outline="natural", seed=59)
skin = ramp(0.45 * r + 0.4 * soft + 0.15 * fine, [(0.1, "#6b6f22"), (0.5, "#959a35"), (0.95, "#c0bd5c")])
skin = mix(mix(skin, "#d6d48c", dot.height * 0.5), "#5d5a1c", p.s * 0.6)
material(relief=0.06, tile_size=0.13, base=surface(albedo=(mix(mix(skin, mix("#b3251b", "#dd5134", fine), p.t), "#2f2f10", p.height.smoothstep(0.24, 0.04))) * (1 - 0.4 * vary * tile_random(p.id, seed=70).value),
    roughness=0.34 - 0.28 * oil + 0.08 * fine + 0.1 * p.t, height=(p.height + 0.01 * fine) * (0.4 + 1.2 * depth)))
