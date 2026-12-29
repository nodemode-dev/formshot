# Pangolin scales, 40 cm across: broad leaf-shaped horn scales overlapping like an artichoke, grooved from the root, chipped tips
chips = 0.4        # worn and chipped tips
@pixel(units=7, out="height id groove edge")
def leaves(x, y):
    best, me, gr, ed = 0, 0, 0, 0
    for k in range(4):
        j = floor(y * 8 / 7) - k
        off = 0.5 * (j % 2)
        for g in range(3):
            i = floor(x - off) + g - 1
            u, v = i % 7, j % 8
            dx = x - i - off - 0.5
            t = (y * 8 / 7 - j) / 2.2
            tip = 0.07 * chips * fbm(x, y, 0.2, 0.2, 661 + u + 7 * v, 4)
            w = 0.66 * sqrt(max(1 - (t * 1.02) ** 3.2 + tip, 0)) * (0.8 + 0.2 * smoothstep(t, 0, 0.4))
            e = w - abs(dx)
            if e > 0 and t > 0 and t < 1.02:
                z = 0.12 + 0.62 * t + 0.16 * smoothstep(e, 0, 0.22) + 0.06 * rnd(u, v, 662)
                if z > best:
                    best, me, ed = z, 1 + u + 7 * v, e
                    gr = 0.5 + 0.5 * noise(dx / (0.35 + 0.8 * t), t, 0.05, 1.5, 663 + u + 7 * v)
    return best, me, gr, ed
s    = leaves()
r    = tile_random(s.id, seed=671).value
d    = fine_detail(id=s.id, size=0.03, specks=0.3, pits=0.2, cracks=0.4, seed=672)
horn = mix("#6d4f33", "#a88253", 0.5 * r + 0.5 * s.groove) * (0.55 + 0.9 * d.tone)
col  = mix(horn, "#d3b88c", (0.12 - s.edge).smoothstep(0, 0.1) * 0.6)
material(relief=0.075, tile_size=0.4, base=surface(albedo=col, roughness=0.42 + 0.16 * d.tint, height=s.height + 0.05 * s.groove + 0.03 * d.height))
