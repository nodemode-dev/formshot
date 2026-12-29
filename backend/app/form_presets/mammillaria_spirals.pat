# Pincushion cactus, 20 cm across: little cones in crossing spirals, a white star of spines on every tip and a ring of pink flowers round the crown
bloom = 0.6        # pink flowers
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=2, out="h id vein fl cone")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_fl = 0
    q_cone = 0
    fl = 0
    for lay in range(1):
        s = 5971 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 8) % 2, (j + 8) % 2
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.35 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.35 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.84 + 0.26 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        f1 = log(max(tan(asin(min(q, 0.999)) / 2), 0.0005))
                        p1, p2 = (13 * th + 8 * f1) / 6.2832, (8 * th - 13 * f1) / 6.2832
                        c1, c2 = floor(p1), floor(p2)
                        a1, a2 = p1 - c1 - 0.5, p2 - c2 - 0.5
                        o, s1 = (8 * a1 - 13 * a2) / 15.2643, (13 * a1 + 8 * a2) / 15.2643
                        nn = c1 * 8 - c2 * 13 + 2000
                        r1 = hypot(s1, o)
                        t1 = atan2(s1, o)
                        ds = sqrt(max(1 - q * q, 0))
                        cone = smoothstep(r1, 0.62, 0.05)
                        st1 = th * 0 + t1 * 14 / 6.2832 + rnd(nn, a + 3 * b, 5985)
                        sp = smoothstep(abs(st1 - round(st1)) * 0.449 * r1, 0.028, 0.01) * smoothstep(r1, 0.56, 0.5)
                        w = max(sp, smoothstep(r1, 0.12, 0.07)) * smoothstep(q, 0.03, 0.12)
                        fl = 0
                        rg = smoothstep(abs(q - 0.44), 0.1, 0.07)
                        if rg > 0.5 and rnd(nn, a + 5 * b, 5986) < bloom:
                            t6 = t1 - 0.7854 * round(t1 / 0.7854)
                            pt = 0.2 * sin(3.1416 * clamp(0.1 + r1 * cos(t6) * 1.65, 0, 1)) ** 0.7 - abs(r1 * sin(t6))
                            if pt > 0 or r1 < 0.12:
                                fl, w = (2 if r1 < 0.12 else 1), 0
                                cone = 1.0 + 0.5 * r1
                        e = 1 - q
                        zz = 0.9 * ds + 0.17 * cone + 0.05 * w
                        if e > 0:
                            z = 0.1 + 0.05 * lay + 0.7 * 0.05 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 2 * b + 4 * lay, w
                                q_fl = fl
                                q_cone = cone
    return best, me, ve, q_fl, q_cone
gr   = rocks(size=0.05, smallest=0.006, seed=5990)
f    = foliage()
s    = tile_random(f.id, seed=5997).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5998)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#33543a", "#6f9462", f.cone.clamp()), mix(mix("#c23a7a", "#e079a4", s), "#e8d06a", (f.fl - 1).clamp()), f.fl.clamp())
col  = mix(col, "#efebe0", f.vein * 0.92) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#7a5f48", "#a98d6c", tile_random(gr.id, seed=5991).value) * (0.5 + 0.7 * d.tone), col, on), roughness=mix(0.92, 0.55, on), height=mix(0.1 * gr.height, f.h + 0.02 * d.height, on))
material(relief=0.16 * (0.5 + depth), tile_size=0.2, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
