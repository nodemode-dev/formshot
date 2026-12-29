# Staghorn coral, 50 cm across: a thicket of blunt branches in tan and blue, beaded with cups, white growing tips
tips = 0.7         # whiteness of the growing tips
@pixel(units=7, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(2):
        for g in range(7):
            for f in range(7):
                i, j = floor(x) + g - 3, floor(y) + f - 3
                u, v = i % 7, j % 7
                cx, cy = i + rnd(u, v, p * 31 + 2102), j + rnd(u, v, p * 31 + 2103)
                th = -1.5708 + 1.9 * (rnd(u, v, p * 31 + 2101) - 0.5)
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 2.7
                c = dy * cos(th) - dx * sin(th) - 0.5 * (2 * rnd(u, v, p * 31 + 2105) - 1) * t * t
                w = 0.27 * (1 - t) ** 0.28
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 2106) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 7 * v + 49 * p, t, c / w
    return best, me, tt, aa

b    = strands()
r    = tile_random(b.id, seed=2111).value
cup  = scatter(count=2600, evenness=0.6, size=0.0085, scale=(0.6, 1), softness=1, seed=2112).height
hole = cup.smoothstep(0.8, 0.95)
on   = b.height.smoothstep(0.05, 0.2)
fine = fbm(freq=70, octaves=5, gain=0.8, seed=2113)
body = mix(mix("#a3753f", "#cfa569", fine), mix("#4f6fae", "#8fa6d6", fine), (r - 0.72).smoothstep(0, 0.02))
col  = mix(body, "#efe9dc", b.t.smoothstep(0.72, 0.98) * tips) * (0.7 + 0.35 * cup) * (1 - 0.45 * hole)
col  = mix("#26343a", col * (0.45 + 0.6 * b.height), on)
material(relief=0.13, tile_size=0.5, base=surface(albedo=col, roughness=0.72, height=b.height + 0.05 * cup * on - 0.04 * hole * on))
