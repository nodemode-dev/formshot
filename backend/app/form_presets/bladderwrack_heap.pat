# Bladderwrack, 50 cm across: leathery olive straps forking again and again, a midrib down each and paired air bladders that pop
wet = 0.6          # how wet it is
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=4, out="h id vein bl")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_bl = 0
    bl = 0
    for lay in range(6):
        s = 4471 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.02 + 0.12 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    v = v + 0.35 * (rnd(a, b, s + 6) - 0.5) * u * u
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        uu = u + 0.9
                        av = abs(v)
                        f2 = 0.5 * max(uu - 0.55, 0)
                        f2 = f2 - 0.32 * max(uu - 1.0, 0)
                        g2 = 0.34 * max(uu - 1.15, 0)
                        c0 = av - f2
                        c1 = abs(c0) - g2
                        wd = 0.105 + 0.02 * sin(uu * 14 + 6 * rnd(a, b, s + 6)) + 0.05 * smoothstep(uu, 1.5, 1.8)
                        e = min(wd - abs(c1), 1.85 - uu)
                        w = smoothstep(abs(c1), 0.03, 0.01)
                        zz = 0.05 * w + 0.03 * sin(uu * 9 + 6 * rnd(a, b, s + 7))
                        bl = 0
                        for k in range(3):
                            pu = 0.42 + 0.42 * k + 0.08 * rnd(a, b, s + 11 + k)
                            pc = abs(c1) - 0.055
                            r2 = hypot((uu - pu) / 0.1, pc / 0.06)
                            if r2 < 1 and rnd(a, b, s + 14 + k) < 0.75:
                                zz = 0.08 + 0.17 * sqrt(1 - r2 * r2)
                                bl, w, e = 1 - r2, 0, 0.1
                        if e > 0:
                            z = 0.1 + 0.13 * lay + 0.7 * 0.13 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_bl = bl
    return best, me, ve, q_bl
f    = foliage()
r    = tile_random(f.id, seed=4491).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4493)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4494)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#3a3a1a"), (0.4, "#5c5524"), (0.75, "#7f7030"), (1, "#a08a3e")]), "#b09a48", f.bl.smoothstep(0.1, 0.8) * 0.5)
col  = mix(col, "#33280f", f.vein * 0.55) * (0.35 + 0.7 * f.h.smoothstep(0.1, 0.95)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#201d17", "#3b362b", g), col, on), roughness=mix(0.92, 0.55 - 0.4 * wet + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.05 * (0.5 + depth), tile_size=0.5, base=base)
