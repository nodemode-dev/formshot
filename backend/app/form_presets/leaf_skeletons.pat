# Skeleton leaves, 30 cm across: last year's leaves eaten down to a lace of veins, pale gold and silver on dark wet ground
lace = 0.6         # how much is only lace
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(2):
        s = 2841 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 0.72:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.95 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.5 * sin(3.1416 * clamp(q, 0, 1) ** 0.85) ** 0.75
                        ed = wide - abs(v)
                        k = q * 7 - 3.6 * abs(v) + 0.25 * (1 if v > 0 else 0)
                        g = abs(k - round(k))
                        d1, w1 = cells(x + 0.37 * lay, y + 0.61 * lay, 0.17, 2850)
                        d2, w2 = cells(x + 0.37 * lay, y + 0.61 * lay, 0.085, 2852)
                        line0 = max(max(0.03 - abs(v), 0.05 - g * 0.6), max(0.011 - d1, 0.0055 - d2))
                        line0 = max(line0, 0.018 - abs(ed))
                        fill = smoothstep(noise(x, y, 0.7, 0.7, 2854 + lay), 0.35 - 1.5 * lace, 0.15 - 1.5 * lace)
                        e = max(line0, 0.03 if fill > 0.5 else 0)
                        if ed < -0.012 or q > 1 or q < 0:
                            e = 0
                        if u < -0.98 and u > -1.04 and abs(v) < 0.03:
                            e = 0.02
                        w = 1 if line0 > 0 else 0
                        zz = 0.05 * smoothstep(abs(v), 0.04, 0) + 0.04 * smoothstep(g, 0.1, 0) + 0.05 * w
                        if e > 0:
                            z = 0.1 + 0.3 * lay + 0.7 * 0.3 * rnd(a, b, s + 9) + zz + 0.14 * (rnd(a, b, s + 8) - 0.4) * u
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
    return best, me, ve
f    = foliage()
r    = tile_random(f.id, seed=2861).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2863)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2864)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix("#8a6a45", "#b3946a", r) * 0.75
col  = mix(col, "#dccba6", f.vein * 0.85) * (0.7 + 0.35 * f.h.smoothstep(0.1, 0.6)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f1b16", "#33291f", g), col, on), roughness=mix(0.92, 0.7, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.022 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
