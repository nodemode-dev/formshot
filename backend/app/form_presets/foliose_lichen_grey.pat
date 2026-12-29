# Leafy shield lichen, 10 cm across: mint-grey rosettes of overlapping rounded lobes, dark at the margins, wrinkled and grainy in the middle
dust = 0.5         # powdery grains
depth = 0.5        # how deep it is, from flat to strong
rain = 0.08        # wet after rain
@pixel(units=3, out="h id vein far tip")
def foliage(x, y):
    best, me, ve = 0, 0, 0
    q_far = 0
    q_tip = 0
    kr, tip = 0, 0
    for lay in range(2):
        s = 4121 + 20 * lay
        px, py = x + 0.37 * lay, y + 0.61 * lay
        for m in range(3):
            for n in range(3):
                i, j = floor(px) + m - 1, floor(py) + n - 1
                a, b = (i + 12) % 3, (j + 12) % 3
                if rnd(a, b, s) < 0.72:
                    dx, dy = px - i - 0.5 - 0.7 * (rnd(a, b, s + 1) - 0.5), py - j - 0.5 - 0.7 * (rnd(a, b, s + 2) - 0.5)
                    t, c = 6.2832 * rnd(a, b, s + 3), 0.62 + 0.45 * rnd(a, b, s + 5)
                    u, v = (dx * cos(t) + dy * sin(t)) / c, (dy * cos(t) - dx * sin(t)) / c
                    if u * u + v * v < 1.1:
                        w, e, zz = 0, 0, 0
                        q = hypot(u, v)
                        th = atan2(v, u)
                        for k in range(7):
                            tt = th * (17) / 6.2832 + 0.41 * k + rnd(a, b, s + 6)
                            kk = round(tt)
                            ta = (tt - kk) * 6.2832 / (17)
                            lu, lv = q * cos(ta), q * sin(ta)
                            pn = floor(kk + 50) % (17)
                            far = (1.0 - 0.125 * k) * (0.9 + 0.12 * rnd(pn, k + 9 * a + 31 * b, 4130))
                            s1 = lu / far
                            ee = (0.135 * (1 - 0.03 * k)) * (min(1, 2 * s1) * sqrt(max(1 - max((s1 - 0.8) / 0.2, 0) ** 2, 0)) * (1 + 0.25 * sin(s1 * 24 + 5 * pn))) - abs(lv)
                            if ee > 0 and s1 > 0 and s1 < 1:
                                zk = 0.34 - 0.035 * k + 0.05 * rnd(pn, k, 4131) + 0.12 * s1 - 6 * lv * lv
                                if zk > zz or e <= 0:
                                    e, zz = ee, zk
                                    w = smoothstep(ee, 0.045, 0.005)
                                    kr, tip = k, s1
                        if e > 0:
                            z = 0.1 + 0.1 * lay + 0.7 * 0.1 * rnd(a, b, s + 9) + zz
                            if z > best:
                                best, me, ve = z, 1 + a + 3 * b + 9 * lay, w
                                q_far = q
                                q_tip = tip
    return best, me, ve, q_far, q_tip
cr   = worley(scale=60, bend=0.6, seed=4135).border.smoothstep(0, 0.35)
so   = scatter(count=1500, shape="disc", size=0.005, scale=(0.3, 1), seed=4136)
bark = broken_plates(size=0.15, smallest=0.01, stretch=3, angle=0, stray=0.2, seed=4137)
f    = foliage()
r    = tile_random(f.id, seed=4141).value
d    = fine_detail(id=f.id, size=0.03, specks=0.3, pits=0.15, seed=4143)
g    = fbm(freq=12, octaves=6, gain=0.65, seed=4144)
on   = f.h.smoothstep(0.02, 0.09)
col  = mix(mix("#8fa695", "#c3cfb9", 0.6 * r + 0.4 * d.tint), "#a7a88a", (0.5 - f.far).smoothstep(0, 0.4) * 0.5) * (0.8 + 0.25 * cr) * (0.45 + 0.6 * f.tip.smoothstep(0.35, 0.95))
col  = mix(col, "#4d5a50", f.vein * 0.65) * (0.6 + 0.45 * f.h.smoothstep(0.1, 0.6)) * (0.72 + 0.5 * d.tone)
col  = mix(col, "#e0e4d4", so.height.smoothstep(0.1, 0.4) * dust * 0.8)
base = surface(albedo=mix(mix("#4a3c30", "#7d6b57", g), col, on), roughness=mix(0.92, 0.8, on), height=mix(0.3 * bark.height, f.h + 0.02 * d.height + 0.05 * cr * (1 - f.far) + 0.05 * so.height * dust, on))
material(relief=0.07 * (0.5 + depth), tile_size=0.1, base=base, layers=[
    layer("rain", surface(albedo="#a9aaa6", roughness=0.1), mask=0.8 * rain, blend_albedo="multiply")])
