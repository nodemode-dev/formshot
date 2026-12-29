# Sunflower field, 1.6 m across: a crowd of sunflowers all looking the same way, gold rays round brown hearts, big rough leaves below
ripe = 0.4         # brown in the hearts
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=4, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(3):
        s = 2201 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.8 + 0.25 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        wide = 0.62 * sin(3.1416 * clamp(q, 0, 1) ** 0.75) ** 0.8
                        e = (wide - abs(v))
                        k = q * 5 - abs(v) * 4
                        w = max(smoothstep(abs(v), 0.035, 0.012), 0.7 * smoothstep(abs(k - round(k)), 0.13, 0.04))
                        if q < 0.02 or q > 1:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.18 * lay + 0.7 * 0.18 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
    return best, me, ve
@pixel(units=4, out="h id vein disc far p1 p2")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    q_disc = 0
    q_far = 0
    q_p1 = 0
    q_p2 = 0
    for lay in range(2):
        s = 2221 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 0.62:
                    dx, dy = px - i - 0.5 - 0.65 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.65 * (rnd(a, b, s + 2) - 0.5)
                    t, c = -0.9 + 0.9 * (rnd(a, b, s + 3) - 0.5), 0.72 + 0.24 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        u = u + 0.1
                        q = hypot(u, v * 1.06)
                        th = atan2(v, u)
                        for k in range(3):
                            n1 = 19 - 2 * k
                            tt = th * n1 / 6.2832 + 0.37 * k
                            kk = round(tt)
                            lv = (tt - kk) * q * 6.2832 / n1
                            lu = (q - 0.35) / (0.62 - 0.06 * k - 0.1 * rnd(kk + 40, a + 5 * b, 2210 + k))
                            ee = 0.105 * sin(3.1416 * clamp(0.18 + 0.82 * lu, 0, 1)) ** 0.7 - abs(lv)
                            if ee > 0 and lu < 1 and q > 0.3:
                                e, zz = ee, 0.07 * k + 0.08 * (1 - lu) - 0.5 * abs(lv)
                                w = smoothstep(abs(lv), 0.02, 0.005) * 0.6
                        if q < 0.43:
                            e, w, zz = 0.2, 0, 0.16 + 0.16 * sqrt(1 - q * q / 0.19)
                        if e > 0:
                            z = 0.1 + 0.24 * lay + 0.7 * 0.24 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_disc = smoothstep(q, 0.44, 0.42)
                                q_far = q
                                q_p1 = fract(8 * log(q + 0.02) + 34 * th / 6.2832)
                                q_p2 = fract(8 * log(q + 0.02) - 21 * th / 6.2832)
    return best, me, ve, q_disc, q_far, q_p1, q_p2
w    = flowers()
wr   = tile_random(w.id, seed=2240).value
f    = foliage()
r    = tile_random(f.id, seed=2251).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2253)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2254)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#3a5f24"), (0.6, "#57833a"), (1, "#86a552")])
col  = mix(col, "#c2cf98", f.vein * 0.45) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.5 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.2 * (0.5 + depth), tile_size=1.6, base=base, layers=[
    layer("sunflowers", surface(albedo=mix(mix(ramp(wr, [(0, "#d99a1a"), (0.6, "#e9b828"), (1, "#f0cc48")]), "#b56a14", 0.6 * w.vein + (0.6 - w.far).clamp()), mix(mix("#8a7a28", "#4a2c16", (w.far * 2.4 * 0.6 + ripe * 0.7).clamp()), "#c9962e", (w.p1 * w.p2).smoothstep(0.35, 0.7)), w.disc), roughness=0.6, height=0.45 + 0.62 * w.h + 0.05 * w.disc * w.p1 * w.p2), mask=w.h.smoothstep(0.02, 0.08), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
