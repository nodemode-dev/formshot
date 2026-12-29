# Echeveria rosettes, 30 cm across: thick spoon-shaped leaves in perfect rosettes, frosted grey-green with rose-pink points
blush = 0.5        # pink on the points
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein ring tip far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_ring = 0
    q_tip = 0
    q_far = 0
    kr, tip = 0, 0
    for lay in range(1):
        s = 3201 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.35 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.35 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.82 + 0.25 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(7):
                            tt = th * (8) / 6.2832 + 0.38 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (8)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (8)
                            far = 0.98 * (1 - 0.115 * k)
                            s1 = lu / far
                            ee = (0.36 * (1 - 0.1 * k)) * (sin(3.1416 * clamp(0.1 + 0.86 * s1, 0, 1) ** 1.9) ** 0.65) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.3 + 0.07 * k + 0.22 * s1 * s1 - 0.9 * lv * lv * s1 - 0.25 * q
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(s1, 0.8, 0.98) * smoothstep(abs(lv), 0.12, 0.0)
                                    kr, tip = k, s1
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_ring = kr
                                q_tip = tip
                                q_far = q
    return best, me, ve, q_ring, q_tip, q_far
@pixel(units=7, out="h id vein")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    kr, tip = 0, 0
    for lay in range(2):
        s = 3211 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 28) % 7, (j + 28) % 7
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.62 + 0.3 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(4):
                            tt = th * (5) / 6.2832 + 0.38 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (5)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (5)
                            far = 0.95 * (1 - 0.2 * k)
                            s1 = lu / far
                            ee = (0.5 * (1 - 0.18 * k)) * (sin(3.1416 * clamp(0.1 + 0.86 * s1, 0, 1) ** 1.6) ** 0.7) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.3 + 0.1 * k + 0.2 * s1 - 0.25 * q
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(abs(lv), 0.02, 0.006)
                                    kr, tip = k, s1
                        if e > 0:
                            z = 0.1 + 0.12 * lay + 0.7 * 0.12 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 7 * b + 49 * lay, w
    return best, me, ve
w    = flowers()
wr   = tile_random(w.id, seed=3221).value
f    = foliage()
r, s = tile_random(f.id, seed=3231).value, tile_random(f.id, seed=3232).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3233)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3234)
on   = f.h.smoothstep(0.02, 0.09)
low  = mix("#5d7f4a", "#9aa867", wr) * (0.5 + 0.7 * w.h)
col  = mix(mix("#6d9580", "#a3bfa8", 0.6 * s + 0.4 * f.tip), mix("#93839a", "#b5a3b0", s), r.smoothstep(0.6, 0.75))
col  = mix(col, "#c9566e", f.vein * blush) * (0.45 + 0.6 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix(mix("#2b251d", "#5a4d3c", g), low, w.h.smoothstep(0.02, 0.1)), col, on), roughness=mix(0.92, 0.55 + 0.12 * d.tone, on), height=mix(0.35 * w.h, f.h + 0.02 * d.height, on))
material(relief=0.12 * (0.5 + depth), tile_size=0.3, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
