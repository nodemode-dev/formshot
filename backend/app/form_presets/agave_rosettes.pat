# Agave rosettes, 1 m across: broad blue-grey leaves with black spines and hooked teeth, the print of the bud still pressed into each
teeth = 0.5        # size of the teeth
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=2, out="h id vein mark tip edge")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_mark = 0
    q_tip = 0
    q_edge = 0
    kr, tip = 0, 0
    pr = 0
    for lay in range(1):
        s = 3301 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 8) % 2, (j + 8) % 2
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.3 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.3 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 1.02 + 0.15 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(5):
                            tt = th * (7) / 6.2832 + 0.41 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (7)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (7)
                            far = 1.0 - 0.14 * k
                            s1 = lu / far
                            ee = (0.235 * (1 - 0.09 * k)) * (sin(3.1416 * clamp(0.22 + 0.78 * s1, 0, 1)) ** 0.6 * (1 - 0.3 * s1) + teeth * 0.16 * smoothstep(abs(s1 * 9 - round(s1 * 9)), 0.3, 0.0)) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.35 + 0.1 * k + 0.22 * s1 * s1 + 1.6 * lv * lv - 0.3 * q
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = max(smoothstep(s1, 0.93, 0.97), smoothstep(ee, 0.028, 0.012) * smoothstep(abs(s1 * 9 - round(s1 * 9)), 0.24, 0.08))
                                    kr, tip = k, s1
                                    pr = smoothstep(abs((abs(lv) + 0.05) / 0.235 - 0.62 * sin(3.1416 * clamp(0.2 + s1 * 1.1, 0, 1))), 0.05, 0.01) * smoothstep(s1, 0.95, 0.6)
                        if e > 0:
                            z = 0.1 + 0.18 * lay + 0.7 * 0.18 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 2 * b + 4 * lay, w
                                q_mark = pr
                                q_tip = tip
                                q_edge = smoothstep(e, 0.03, 0.008)
    return best, me, ve, q_mark, q_tip, q_edge
f    = foliage()
r    = tile_random(f.id, seed=3321).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3323)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3324)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#5f7f7c", "#93aca2", 0.5 * r + 0.5 * f.tip), "#c2cfc0", f.mark * 0.5) * (1 - 0.45 * f.edge)
col  = mix(col, "#33241e", f.vein * 0.9) * (0.4 + 0.65 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#6d5b45", "#a08a6c", g), col, on), roughness=mix(0.92, 0.5 + 0.12 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.17 * (0.5 + depth), tile_size=1.0, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
