# Zebra haworthia, 20 cm across: stiff dark green spikes ringed with rows of raised white beads, star on star
white = 0.7        # white bands
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein tip edge")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_tip = 0
    q_edge = 0
    kr, tip = 0, 0
    for lay in range(2):
        s = 3271 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.95 + 0.18 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(3):
                            tt = th * (7) / 6.2832 + 0.38 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (7)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (7)
                            far = 1.0 - 0.2 * k
                            s1 = lu / far
                            ee = (0.155 * (1 - 0.05 * k)) * ((1.04 - s1) ** 0.75 * min(1, 5 * s1 + 0.4)) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.25 + 0.13 * k + 0.12 * s1 - 2.5 * lv * lv - 0.2 * q
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(abs(s1 * 7 - round(s1 * 7)), 0.24, 0.12) * smoothstep(abs(sin(lv * 70 + 3 * round(s1 * 7))), 0.15, 0.5) * smoothstep(ee, 0.01, 0.035)
                                    kr, tip = k, s1
                        if e > 0:
                            z = 0.1 + 0.3 * lay + 0.7 * 0.3 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_tip = tip
                                q_edge = smoothstep(e, 0.05, 0)
    return best, me, ve, q_tip, q_edge
f    = foliage()
r    = tile_random(f.id, seed=3291).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3293)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3294)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#24422c", "#47683a", r), "#7a5a3a", f.tip.smoothstep(0.85, 1) * 0.6)
col  = mix(col, "#e6e6da", f.vein * white) * (0.45 + 0.6 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
col  = col * (1 - 0.6 * f.edge)
base = surface(albedo=mix(mix("#2a241c", "#574a3a", g), col, on), roughness=mix(0.92, 0.42 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.04 * f.vein, on))
material(relief=0.1 * (0.5 + depth), tile_size=0.2, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
