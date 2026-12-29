# Dandelions, 50 cm across: thick yellow dandelion suns over jagged leaves, here and there a grey seed clock ready to blow
clocks = 0.25      # share of seed clocks
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    for lay in range(5):
        s = 5261 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.75 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.75 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.9 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = (u + 1) / 2
                        av = abs(v)
                        sw = q * 6 + 1.6 * av
                        tooth = sw - floor(sw)
                        wide = 0.2 * smoothstep(q, 0, 0.7) * smoothstep(q, 1.02, 0.85) * (0.45 + 0.75 * (1 - tooth)) + 0.035
                        e = wide - av
                        w = smoothstep(av, 0.04, 0.012)
                        zz = 0.4 * av
                        if q < 0.01 or q > 0.99:
                            e = 0
                        if e > 0:
                            z = 0.1 + 0.13 * lay + 0.7 * 0.13 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
    return best, me, ve
@pixel(units=5, out="h id vein ck")
def flowers(x, y):
    best, me, ve = 0, 0, 0
    q_ck = 0
    ck = 0
    for lay in range(2):
        s = 5281 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 0.42:
                    dx, dy = px - i - 0.5 - 0.85 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.85 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.44 + 0.2 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        ck = 1 if rnd(a, b, s + 10) < clocks else 0
                        e, zz = 0, 0
                        if ck < 1:
                            for k in range(4):
                                n1 = 26 - 5 * k
                                tt = th * n1 / 6.2832 + 0.4 * k
                                kk = round(tt)
                                lv = (tt - kk) * q * 6.2832 / n1
                                far = (0.98 - 0.22 * k) * (0.88 + 0.12 * rnd(kk + 40, a + 6 * b, 5290 + k))
                                ee = min(0.075 - abs(lv), (far - q) * 0.5)
                                if ee > 0:
                                    e, zz, w = ee, 0.14 + 0.09 * k - 0.14 * q - 1.5 * abs(lv), smoothstep(ee, 0.02, 0)
                        else:
                            st = max(smoothstep(abs(sin(th * 13 + 3 * q)), 0.3, 0.1), smoothstep(abs(sin(q * 15 + 2 * sin(5 * th))), 0.25, 0.05)) + smoothstep(q, 0.2, 0.12)
                            e = 0.97 - q if st > 0.3 or q > 0.86 or q < 0.18 else 0
                            zz = 0.45 * sqrt(max(1 - q * q, 0)) + 0.1
                            w = smoothstep(q, 0.18, 0.12)
                        if e > 0:
                            z = 0.1 + 0.2 * lay + 0.7 * 0.2 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_ck = ck
    return best, me, ve, q_ck
w    = flowers()
wr   = tile_random(w.id, seed=5295).value
f    = foliage()
r    = tile_random(f.id, seed=5301).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=5303)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=5304)
on   = f.h.smoothstep(0.02, 0.09)
col  = ramp(r, [(0, "#2f5a22"), (0.6, "#4a7f2e"), (1, "#7aa844")])
col  = mix(col, "#b8c98a", f.vein * 0.6) * (0.5 + 0.55 * f.h.smoothstep(0.1, 0.9)) * (0.72 + 0.5 * d.tone)
base = surface(albedo=mix(mix("#2f4a1e", "#4f7030", g), col, on), roughness=mix(0.92, 0.5 + 0.15 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height, on))
material(relief=0.045 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("suns and clocks", surface(albedo=mix(mix(mix("#e0a51a", "#f0cc30", wr), "#b5780f", w.vein * 0.5), mix("#d9d9d2", "#6b5c48", w.vein), w.ck) * (0.75 + 0.4 * d.tone), roughness=0.6, height=0.5 + 0.7 * w.h), mask=w.h.smoothstep(0.02, 0.08), height=replace(level=0, scale=1)),
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
