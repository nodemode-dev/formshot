# Muesli, 10 cm across: rolled oat flakes, wrinkled raisins, hazelnut halves and red berries tumbled together
fruit = 0.4        # share of raisins and berries
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=7, out="height id a b t s")
def mix_(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 7, j % 7
            for k in range(2):
                q = 330 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                kind = rnd(u, v, q + 5)
                if kind > 0.55 * fruit + 0.1:
                    e = 1 - (a / 0.62) ** 2 - (b / 0.46) ** 2 + 0.12 * sin(5 * atan2(b, a) + 9 * rnd(u, v, q + 6))
                    if e > 0:
                        t = 1
                        s = smoothstep(abs(b), 0.05, 0.015)
                        h = 0.06 + 0.5 * z + 0.12 * smoothstep(e, 0, 0.4) - 0.05 * s + 0.25 * (rnd(u, v, q + 7) - 0.5) * a + 0.25 * (rnd(u, v, q + 8) - 0.5) * b
                elif kind > 0.28 * fruit + 0.1:
                    e = 1 - (a / 0.52) ** 2 - (b / 0.38) ** 2
                    if e > 0:
                        t = 2
                        s = 0.5 + 0.5 * sin(b * 24 + 3 * sin(a * 11 + 6 * rnd(u, v, q + 6)))
                        h = 0.1 + 0.4 * z + 0.3 * sqrt(e) + 0.08 * s
                elif kind > 0.1:
                    e = 1 - (a / 0.36) ** 2 - (b / 0.34) ** 2
                    if e > 0:
                        t = 3
                        h = 0.14 + 0.4 * z + 0.32 * sqrt(e)
                else:
                    e = 1 - (a / 0.5) ** 2 - (b / 0.5) ** 2
                    if e > 0:
                        t = 4
                        h = 0.14 + 0.4 * z + 0.3 * sqrt(e)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 7 * v + 49 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = mix_()
r    = tile_random(p.id, seed=337).value
d    = fine_detail(id=p.id, size=0.02, specks=0.4, pits=0.2, seed=346)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=354)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=365)
oat  = mix(mix("#c79a5c", "#ecd6a6", 0.4 * r + 0.3 * soft + 0.3 * fine), "#a8743c", p.s * 0.6)
rai  = mix("#3a201c", "#6b3c2e", p.s)
ber  = mix("#8e1b26", "#c23a3c", r)
nut  = mix("#d2a56a", "#edd3a0", soft)
col  = mix(mix(mix(oat, rai, (p.t - 1.5).smoothstep(0, 0.01)), ber, (p.t - 2.5).smoothstep(0, 0.01)), nut, (p.t - 3.5).smoothstep(0, 0.01))
material(relief=0.05, tile_size=0.1, base=surface(albedo=(mix(col * (0.6 + 0.8 * d.tone), "#4a2f18", p.height.smoothstep(0.18, 0.03))) * (1 - 0.4 * vary * tile_random(p.id, seed=372).value),
    roughness=0.7 + 0.15 * fine, height=(p.height + 0.02 * d.height) * (0.4 + 1.2 * depth)))
