# Diatoms, 1 mm across: glass shells of microscopic algae: discs with rays of pores, ribbed boats, needles and triangles, golden and blue
gold = 0.5         # golden or blue
depth = 0.5        # how deep it is, from flat to strong
@pixel(units=4, out="h id vein rim")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_rim = 0
    ty = 0
    for lay in range(3):
        s = 6101 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 16) % 4, (j + 16) % 4
                if rnd(a, b, s) < 0.8:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.5 + 0.42 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        ty = floor(rnd(a, b, s + 10) * 4)
                        e, w, zz = 0, 0, 0
                        if ty < 1 or ty > 2.5:
                            n1 = 16 if ty < 1 else 24
                            k = th * n1 / 6.2832
                            g = abs(k - round(k))
                            e = 0.97 - q
                            pq = q * 11
                            k2 = th * floor(pq) * 5 / 6.2832
                            dt = hypot(pq - floor(pq) - 0.5, (k2 - floor(k2) - 0.5) * 1.1)
                            w = smoothstep(dt, 0.36, 0.22) * smoothstep(q, 0.12, 0.2) * smoothstep(q, 0.88, 0.84)
                            ray = smoothstep(g * q, 0.03, 0.012) * (1 if ty < 1 else 0)
                            w = w * (1 - ray)
                            zz = 0.15 - 0.05 * w + 0.07 * smoothstep(abs(q - 0.92), 0.05, 0.02) + 0.05 * ray + 0.05 * smoothstep(q, 0.14, 0.1)
                        elif ty < 2:
                            wd = 0.33 * (1 - u * u) ** 0.8
                            e = wd - abs(v) if abs(u) < 1 else 0
                            k = u * 17
                            g = abs(k - round(k))
                            w = smoothstep(g, 0.3, 0.16) * smoothstep(abs(v), 0.05, 0.08) * smoothstep(e, 0.03, 0.06)
                            zz = 0.18 - 0.06 * w + 0.05 * smoothstep(abs(v), 0.03, 0.01) + 0.04 * smoothstep(e, 0.05, 0.0)
                        else:
                            t3 = th - 2.0944 * round(th / 2.0944)
                            far = 0.62 + 0.36 * cos(1.5 * t3) ** 3
                            e = far - q
                            gx, gy = u * 9 + 0.5 * (floor(v * 9) % 2), v * 9
                            w = smoothstep(hypot(gx - floor(gx) - 0.5, gy - floor(gy) - 0.5), 0.36, 0.22) * smoothstep(e, 0.06, 0.1)
                            zz = 0.17 - 0.06 * w + 0.07 * smoothstep(abs(e - 0.04), 0.04, 0.01)
                        if e > 0:
                            z = 0.1 + 0.16 * lay + 0.7 * 0.16 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 4 * b + 16 * lay, w
                                q_rim = smoothstep(e, 0.1, 0.02)
    return best, me, ve, q_rim
f    = foliage()
r, s = tile_random(f.id, seed=6121).value, tile_random(f.id, seed=6122).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=6123)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=6124)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(mix("#c9963a", "#e6c878", r), mix("#5f93a8", "#a9cfd4", s), (tile_random(f.id, seed=6119).value - gold).smoothstep(-0.02, 0.02)), "#f0ecd8", f.rim * 0.5)
col  = mix(col, "#6b4a2a", f.vein * 0.6) * (0.55 + 0.5 * f.h.smoothstep(0.1, 0.6)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#24303a", "#3a4a54", g), col, on), roughness=mix(0.92, 0.14 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.06 * (0.5 + depth), tile_size=0.001, base=base)
