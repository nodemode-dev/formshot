# Nougat with nuts, 14 cm across: white chewy nougat slab cut across, whole almonds, green pistachios and red cherries inside
nuts = 0.5         # share of nuts
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=7, out="height id a b t s")
def bits(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 7, j % 7
            for k in range(2):
                q = 643 + 20 * k
                dx, dy = x - i - 0.5 - 0.9 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                if rnd(u, v, q + 5) < 0.5 + 0.5 * nuts:
                    kind = rnd(u, v, q + 6)
                    ln = 0.52 if kind < 0.5 else 0.3
                    wd = 0.28 if kind < 0.5 else 0.2
                    e = 1 - (a / ln) ** 2 - (b / (wd * (1 - 0.35 * a / ln))) ** 2
                    if e > 0:
                        t = 1 if kind < 0.5 else 2 if kind < 0.8 else 3
                        s = e
                        h = 0.4 + 0.5 * z
                if h > best:
                    best, me, pa, pb = h, 1 + u + 7 * v + 49 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = bits()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=653)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=663)
skin = p.s.smoothstep(0.14, 0.04)
alm  = mix(mix("#ecd7ae", "#f2e4c4", fine), "#8a5128", skin)
pis  = mix(mix("#8aa04a", "#b5c26c", fine), "#6a3f4a", skin)
che  = mix("#a3202b", "#cf4544", soft)
nut  = mix(mix(alm, pis, (p.t - 1.5).smoothstep(0, 0.01)), che, (p.t - 2.5).smoothstep(0, 0.01))
on   = p.height.smoothstep(0.02, 0.1) * p.s.smoothstep(0, 0.03)
pull = warp(aniso_noise(scale=(12, 60), octaves=4, gain=0.7, seed=673), amount=0.05, freq=4, octaves=3, seed=683)
air  = scatter(count=700, size=0.0045, scale=(0.2, 1), softness=1, seed=693)
material(relief=0.009, tile_size=0.14, base=surface(albedo=(mix(mix("#e2d5bf", "#f0ebdf", 0.5 * pull + 0.3 * soft + 0.2 * fine) * (1 - 0.15 * air.height), nut, on)) * (1 - 0.4 * vary * tile_random(p.id, seed=703).value),
    roughness=mix(0.42 + 0.15 * fine, 0.6, on), height=(0.45 + 0.16 * pull - 0.25 * air.height * (1 - on) + on * (0.12 + 0.08 * fine)) * (0.4 + 1.2 * depth)))
