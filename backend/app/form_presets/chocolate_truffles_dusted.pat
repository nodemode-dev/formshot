# Chocolate truffles, 18 cm across: hand-rolled balls in cocoa powder, some dipped with a glossy swirl, lying close
cocoa = 0.6        # cocoa powder
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t")
def balls(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(1):
                q = 272 + 20 * k
                dx, dy = x - i - 0.5 - 0.35 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.35 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                w = 0.52 + 0.06 * rnd(u, v, q + 5) + 0.02 * sin(3 * atan2(b, a) + 6 * rnd(u, v, q + 6))
                d = hypot(a, b) / w
                if d < 1:
                    s = rnd(u, v, q + 7) > 0.6
                    t = s
                    h = 0.1 + 0.25 * z + 0.6 * sqrt(1 - d * d)
                    if s > 0.5:
                        q1 = a * 7 + 0.8 * sin(b * 5)
                        h += 0.05 * smoothstep(abs(q1 - round(q1)), 0.28, 0.1)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = balls()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=281)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=289)
crumb = fbm(freq=36, octaves=5, gain=0.8, seed=300)
dust = (0.45 * crumb + 0.4 * fine + 0.2 * soft - 0.7 + 0.6 * cocoa).smoothstep(0, 0.25) * (1 - p.t)
choc = mix("#452b20", "#583527", 0.6 * soft + 0.4 * p.height)
material(relief=0.08, tile_size=0.18, base=surface(albedo=(mix(mix(choc, mix("#7d4e31", "#a37149", fine), dust), "#3a2a22", p.height.smoothstep(0.35, 0.05))) * (1 - 0.4 * vary * tile_random(p.id, seed=307).value),
    roughness=mix(mix(0.5, 0.92, dust), 0.14, p.t), height=(p.height + (0.05 * crumb + 0.02 * fine) * (1 - p.t) * p.height.smoothstep(0.05, 0.3)) * (0.4 + 1.2 * depth)))
