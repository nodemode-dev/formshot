# Stinging nettles, 50 cm across: heart-shaped saw-edged leaves in crossed pairs, quilted between the veins and set with glassy stinging hairs
hairs = 0.5        # stinging hairs
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=5, out="h id vein yng")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_yng = 0
    yng = 0
    for lay in range(3):
        s = 2901 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 20) % 5, (j + 20) % 5
                if rnd(a, b, s) < 1:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.88 + 0.22 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(2):
                            tt = th + 1.5708 * k
                            tt = tt - 3.1416 * round(tt / 3.1416)
                            lu, lv = q * cos(tt), q * sin(tt)
                            s1 = (lu - 0.1) / (0.9 - 0.3 * k)
                            wd = (0.4 - 0.12 * k) * sin(3.1416 * clamp(s1, 0, 1) ** 0.62) ** 0.85
                            sw = s1 * 11 - 3 * abs(lv)
                            wd = wd * (0.86 + 0.2 * (sw - floor(sw)))
                            ee = wd - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                kk = s1 * 6 - 6 * abs(lv)
                                g = abs(kk - round(kk))
                                e, w = ee, max(smoothstep(abs(lv), 0.025, 0.008), 0.6 * smoothstep(g, 0.13, 0.04))
                                zz = 0.16 * k + 0.12 * g - 0.12 * abs(lv) - 0.1 * s1
                                yng = k
                        if e > 0:
                            z = 0.1 + 0.25 * lay + 0.7 * 0.25 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 5 * b + 25 * lay, w
                                q_yng = yng
    return best, me, ve, q_yng
hr   = scatter(count=1500, shape="line", size=0.009, scale=(0.4, 1), aspect=0.09, seed=2915)
f    = foliage()
r    = tile_random(f.id, seed=2921).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=2923)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=2924)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(ramp(r, [(0, "#2f5a26"), (0.6, "#467a30"), (1, "#6b9a40")]), "#82ab4c", f.yng * 0.6)
col  = mix(col, "#a9c47c", f.vein * 0.35) * (0.5 + 0.55 * f.h.smoothstep(0.1, 1.0)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#dbe4c6", hr.height.smoothstep(0.2, 0.6) * hairs * 0.8)
base = surface(albedo=mix(mix("#1f2415", "#3a3620", g), col, on), roughness=mix(0.92, 0.58 + 0.1 * d.tone, on), height=mix(0.08 * g + 0.03 * d.height, f.h + 0.02 * d.height + 0.04 * hr.height * hairs, on))
material(relief=0.06 * (0.5 + depth), tile_size=0.5, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
