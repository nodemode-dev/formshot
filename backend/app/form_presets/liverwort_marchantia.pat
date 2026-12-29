# Liverwort, 12 cm across: flat forking green ribbons creeping over mud, hexagon-patterned, with little splash cups full of beads
cups = 0.6         # how many cups
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein rim cup")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rim = 0
    q_cup = 0
    cp, rm = 0, 0
    for lay in range(4):
        s = 4061 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.92 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        uu = u + 0.75
                        av = abs(v)
                        f2 = 0.62 * max(uu - 0.65, 0) - 0.1 * max(uu - 1.2, 0)
                        g2 = max(uu - 1.15, 0) * 0.42
                        c0 = abs(av - f2)
                        c1 = abs(c0 - g2)
                        wd = 0.21 + 0.05 * sin(uu * 9 + 6 * rnd(a, b, s + 6)) - 0.02 * uu
                        e = min(min(wd - c1, (1.68 - 0.2 * av - uu) * 0.9), uu * 0.8 + 0.12)
                        w = smoothstep(c1, 0.05, 0.015)
                        cp = hypot(uu - 0.5 - 0.5 * rnd(a, b, s + 10), v) / 0.13
                        rm = smoothstep(e, 0.06, 0)
                        zz = -0.12 * smoothstep(c1, 0.12, 0) + 0.1 * smoothstep(e, 0, 0.1) + 0.12 * rnd(a, b, s + 8)
                        if cp < 1 and rnd(a, b, s + 11) < cups:
                            e, w = 0.2, 0
                            zz += 0.12 * smoothstep(cp, 1, 0.8) - 0.16 * smoothstep(cp, 0.75, 0.6) + 0.07 * smoothstep(cp, 0.62, 0.5) * abs(sin(uu * 70) * sin(v * 70))
                        else:
                            cp = 0
                        if e > 0:
                            z = 0.1 + 0.14 * lay + 0.7 * 0.14 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_rim = rm
                                q_cup = cp
    return best, me, ve, q_rim, q_cup
hx   = hex(count=(38, 44), gap=0.002, bevel=0.006, wear=0.3, seed=4075)
f    = foliage()
r    = tile_random(f.id, seed=4081).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4083)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4084)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix("#3f7030", "#74a040", 0.6 * r + 0.4 * d.tint), "#8a9a4c", f.rim * 0.5) * (0.8 + 0.28 * hx.height), "#a9cc62", f.cup.smoothstep(0, 0.05) * (0.35 + 0.65 * f.cup.smoothstep(0.7, 0.85)))
col  = mix(col, "#2c4a22", f.vein * 0.6) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2c2318", "#54452f", g), col, on), roughness=mix(0.92, 0.36 + 0.14 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.035 * hx.height, on))
material(relief=0.05 * (0.5 + depth), tile_size=0.12, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
