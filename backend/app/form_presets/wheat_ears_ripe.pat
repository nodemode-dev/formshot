# Ripe wheat, 30 cm across: heavy golden ears crossing each other, plump grains in two braided rows on straw-coloured stalks
ripe = 0.7         # from green to gold
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein q")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_q = 0
    for lay in range(7):
        s = 5001 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = -1.5708 + 1.5 * (rnd(a, b, s + 3) - 0.5), 1.0 + 0.15 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.35 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        av = abs(v)
                        sd = 1 if v > 0 else 0
                        k = q * 16 - 1.6 * av + 0.5 * sd
                        j = floor(k)
                        g = k - j
                        e = 0
                        if q > 0.32:
                            wd = 0.15 * smoothstep(q, 0.3, 0.42) * smoothstep(q, 1.02, 0.8)
                            gr = 1 - ((g - 0.45) / 0.5) ** 2 - ((av - 0.45 * wd) / (0.62 * wd + 0.001)) ** 2
                            e = min(max(gr, 0.12 if av < wd else 0), (wd - av) * 9)
                            zz = 0.2 * sqrt(clamp(gr, 0, 1)) + 0.08 * (1 - av / 0.2)
                            w = smoothstep(gr, 0.35, 0.05)
                        if q < 0.4 and av < 0.022:
                            e, w, zz = 0.05, 0, 0.02
                        if e > 0:
                            z = 0.1 + 0.13 * lay + 0.7 * 0.13 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_q = q
    return best, me, ve, q_q
f    = foliage()
r, s = tile_random(f.id, seed=5021).value, tile_random(f.id, seed=5022).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5023)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5024)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#7f8f45"), (0.6, "#a3ab58"), (1, "#c3c376")]), ramp(r, [(0, "#b0803a"), (0.5, "#cf9f50"), (1, "#e3c17c")]), (ripe * 1.3 - 0.2 + 0.3 * (s - 0.5)).clamp())
col  = mix(col, "#7a5426", f.vein * 0.6) * (0.3 + 0.75 * f.h.smoothstep(0.1, 1.1)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#33261a", "#6a5232", g), col, on), roughness=mix(0.92, 0.6, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.08 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
