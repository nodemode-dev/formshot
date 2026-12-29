# Crocuses in the grass, 40 cm across: purple, lilac and white crocus cups with dark feathered veins and orange stigmas, pushing up through winter grass
purple = 0.5       # more purple or more white
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein orange far")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    q_orange = 0
    q_far = 0
    or1 = 0
    for lay in range(2):
        s = 2261 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 0.62:
                    dx, dy = px - i - 0.5 - 0.85 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.85 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.58 + 0.24 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(2):
                            tt = th + 1.0472 * k
                            tt = tt - 2.0944 * round(tt / 2.0944)
                            lu, lv = q * cos(tt), q * sin(tt)
                            ee = 0.29 * sin(3.1416 * clamp(0.05 + 0.95 * lu / (1 - 0.1 * k), 0, 1) ** 1.3) ** 0.7 - abs(lv)
                            if ee > e and lu < 1:
                                e, zz = ee, 0.55 * smoothstep(lu, 0, 0.75) - 0.1 * lu * lu - 0.05 * k - 0.6 * lv * lv
                                w = smoothstep(abs(sin(lv * 30 + 0.9 * sin(lu * 20))), 0.45, 0.05) * smoothstep(lu, 1, 0.3) + smoothstep(abs(lv), 0.03, 0.01) * 0.5
                        if q < 0.2 and abs(sin(1.5 * th + 6 * q)) < 0.6:
                            e, w, zz = 0.2, 0, 0.32
                            or1 = 1
                        else:
                            or1 = 0
                        if e > 0:
                            z = 0.1 + 0.16 * lay + 0.7 * 0.16 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_orange = or1
                                q_far = q
    return best, me, ve, q_orange, q_far
w    = flowers()
wr   = tile_random(w.id, seed=2280).value
a    = plants(habit="grass", count=700, size=0.13, leaf=0.007, fullness=0.7, upright=0.3, dead=0.4, seed=2290)
b    = plants(habit="grass", count=700, size=0.13, leaf=0.007, fullness=0.7, upright=0.2, dead=0.4, seed=2291)
d    = fine_detail(size=0.03, specks=0.3, pits=0.2, seed=2292)
g    = fbm(freq=5, octaves=6, gain=0.6, seed=2293)
ta, tb = tile_random(a.id, seed=2294).value, tile_random(b.id, seed=2295).value
ca   = mix(ramp(ta, [(0, "#4a6a34"), (0.6, "#69893f"), (1, "#94a55c")]), "#b8a566", a.dry * 0.7) * (0.75 + 0.4 * a.tip)
cb   = mix(ramp(tb, [(0, "#4a6a34"), (0.6, "#69893f"), (1, "#94a55c")]) * 0.6, "#8d7d49", b.dry * 0.7)
turf = mix(mix("#33291c" * (0.6 + 0.6 * d.tone), cb, b.leaf), ca, a.leaf)
lawn = max(0.08 * g, max(b.leaf * (0.15 + 0.3 * b.height), a.leaf * (0.32 + 0.35 * a.height)))
on   = w.h.smoothstep(0.02, 0.08)
material(relief=0.06 * (0.5 + depth), tile_size=0.4, base=surface(albedo=mix(turf, mix(mix(ramp((wr + purple - 0.5).clamp(), [(0, "#e6e2ea"), (0.28, "#d8cfe4"), (0.34, "#a88cc8"), (0.65, "#7f5cb0"), (1, "#5b3a94")]), "#48307a", w.vein * 0.55), "#dd7a1c", w.orange), on), roughness=mix(0.7, 0.45, on), height=mix(lawn, 0.5 + 0.8 * w.h, on)), layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
