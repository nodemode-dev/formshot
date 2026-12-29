# Gerberas, 40 cm across: a crush of big daisies in orange, coral, yellow and pink, two rows of rays round a dark fringed eye
eye = 0.6          # dark eyes
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein disc far")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_disc = 0
    q_far = 0
    kr, tip = 0, 0
    ds = 0
    for lay in range(2):
        s = 3561 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.55 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.55 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.72 + 0.25 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(2):
                            tt = th * (24) / 6.2832 + 0.5 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (24)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (24)
                            far = 1.0 - 0.08 * k - 0.05 * rnd(pn, k + 5 * a + 17 * b, 3570)
                            s1 = lu / far
                            ee = (0.125) * (min(1, 1.6 * s1 + 0.2) * smoothstep(s1, 1.0, 0.82) ** 0.6) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.12 + 0.1 * k + 0.12 * s1 - 5 * lv * lv - 0.12 * s1 * s1 + 0.04 * rnd(pn, a + 17 * b, 3571)
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(abs(abs(lv) - 0.022), 0.01, 0.002) * 0.7
                                    kr, tip = k, s1
                        ds = 0
                        if q < 0.36:
                            ds = 1 if q > 0.2 else 2
                            fr = abs(sin(th * 22 + 2 * floor(q * 14)))
                            e, w = 0.2, 0
                            zz = 0.28 + 0.1 * fr * smoothstep(q, 0.05, 0.2) + (0.05 if q < 0.2 else 0)
                        if e > 0:
                            z = 0.1 + 0.26 * lay + 0.7 * 0.26 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_disc = ds
                                q_far = q
    return best, me, ve, q_disc, q_far
f    = foliage()
r    = tile_random(f.id, seed=3581).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3583)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3584)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix(ramp(r, [(0, "#d8481f"), (0.22, "#e8763a"), (0.42, "#e9b52e"), (0.6, "#e07a8c"), (0.78, "#c42a52"), (0.92, "#efe3cc")], interpolation="constant"), "#f0dfb0", (0.55 - f.far).smoothstep(0, 0.3) * 0.5), mix(mix("#d8b24a", "#3a2320", eye), mix("#8f9a45", "#2f211c", eye), (f.disc - 1).clamp()), f.disc.clamp())
col  = mix(col, "#7a2a1c", f.vein * 0.25) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.8)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#1f2f18", "#3d5a2a", g), col, on), roughness=mix(0.92, 0.5 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.08 * (0.5 + depth), tile_size=0.4, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
