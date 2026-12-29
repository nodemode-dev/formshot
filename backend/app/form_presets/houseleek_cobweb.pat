# Cobweb houseleek, 15 cm across: tight little rosettes, wine-tipped, every point tied to the next by white threads like a spider web
web = 0.6          # threads
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein web tip")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_web = 0
    q_tip = 0
    kr, tip = 0, 0
    wb = 0
    for lay in range(2):
        s = 3241 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.6 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.6 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.55 + 0.3 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(6):
                            tt = th * (11) / 6.2832 + 0.38 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (11)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (11)
                            far = 0.97 * (1 - 0.14 * k)
                            s1 = lu / far
                            ee = (0.2 * (1 - 0.1 * k)) * (sin(3.1416 * clamp(0.2 + 0.78 * s1, 0, 1) ** 1.3) ** 0.7) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.45 * sqrt(max(1 - q * q, 0)) + 0.035 * k + 0.13 * s1 - 1.6 * lv * lv
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(s1, 0.72, 0.95)
                                    kr, tip = k, s1
                        g3 = abs(sin(th * 5.5 + 2.2 * sin(q * 9)))
                        g4 = abs(sin(th * 5.5 - 2.6 * q))
                        wb = max(smoothstep(g3 * q, 0.05, 0.01), smoothstep(g4 * q, 0.05, 0.01)) * smoothstep(q, 0.72, 0.35)
                        wb = max(wb, smoothstep(q, 0.2, 0.05) * 0.9)
                        if e > 0:
                            z = 0.1 + 0.1 * lay + 0.7 * 0.1 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_web = wb
                                q_tip = tip
    return best, me, ve, q_web, q_tip
f    = foliage()
r    = tile_random(f.id, seed=3261).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=3263)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=3264)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix("#5d8a48", "#8fb068", 0.5 * r + 0.5 * f.tip)
col  = mix(col, "#7a2a3a", f.vein * 0.8) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#e9e8de", (f.web * (0.4 + 0.9 * d.tone)).clamp() * web)
base = surface(albedo=mix(mix("#4a443a", "#8a8272", g), col, on), roughness=mix(0.92, 0.5, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.03 * f.web * web, on))
material(relief=0.09 * (0.5 + depth), tile_size=0.15, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
