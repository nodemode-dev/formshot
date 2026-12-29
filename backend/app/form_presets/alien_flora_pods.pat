# Alien flora, 1 m across: fleshy rosettes of curled teal fronds, orange pods with glowing tips, blue moss between them
@pixel(units=4, out="height id ty tn rt")
def flora(x, y):
    best, me, o_ty, o_tn, o_rt = 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(1):
                q = 40 * k
                px, py = x - i - (0.15 + 0.7 * rnd(a0, b0, 1381 + q)), y - j - (0.15 + 0.7 * rnd(a0, b0, 1382 + q))
                an = 6.2832 * rnd(a0, b0, 1383 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1384 + q)
                n_ = 6 + floor(5 * rnd(a0, b0, 1384 + q))
                sz = 0.5 + 0.34 * lf
                rr, aa = hypot(u, v), atan2(v, u)
                hh, e, ty, tn = 0, -1, 0, 0
                for w in range(2):
                    s_ = sz * (1 - 0.36 * w)
                    t = (aa + 0.9 * rr / sz * (1 - 2 * w)) * n_ / 6.2832 + 0.5 * w
                    f = (t - floor(t) - 0.5) * 2
                    w2 = 0.95 * sin(3.1416 * clamp(rr / s_, 0, 1) ** 0.7) ** 0.6
                    if rr < s_ and abs(f) < w2:
                        z_ = 0.12 + 0.2 * rnd(a0, b0, 1386 + q) + 0.24 * w + 0.3 * rr / s_ * (1 - 0.7 * rr / s_) + 0.1 * (1 - (f / w2) ** 2)
                        if z_ > hh:
                            hh, e, ty, tn = z_, 1, 1, abs(f / w2)
                pr = 0.17 * sz / 0.7
                if rr < pr:
                    z_ = 0.75 + 1.1 * sqrt(max(pr * pr - rr * rr, 0))
                    hh, e, ty, tn = z_, 1, 2, rr / pr
                rt = rr / sz
                if e > 0 and hh > best:
                    best, me, o_ty, o_tn, o_rt = hh, 1 + a0 + 4 * b0 + 16 * k, ty, tn, rt
    return best, me, o_ty, o_tn, o_rt
glow = 0.6         # light in the pods
s    = flora()
r    = tile_random(s.id, seed=1387).value
moss = plants(habit="rosette", count=1200, size=0.03, leaf=0.005, fullness=0.8, dead=0, seed=1388)
soft = fbm(freq=6, octaves=6, gain=0.6, seed=1389)
d    = fine_detail(size=0.02, specks=0.35, pits=0.3, seed=1390)
fr   = mix(mix("#1f6a70", "#3fa890", r), "#c04a8a", s.rt.smoothstep(0.55, 0.95) * 0.75) * (0.7 + 0.5 * d.tone)
fr   = mix(fr, "#a8e0c0", (0.2 - s.tn).smoothstep(0, 0.12) * 0.5)
pod  = mix("#f8c070", "#c8502a", s.tn.smoothstep(0.2, 0.95))
isp  = (s.ty - 1.5).smoothstep(0, 0.01)
on   = s.height.smoothstep(0.02, 0.06)
gr   = mix("#2a3a5a", "#5a7fa8", (1.4 * moss.height + 0.3 * soft).clamp())
material(relief=0.09, tile_size=1.0, base=surface(albedo=mix(gr, mix(fr, pod, isp), on), roughness=mix(0.8, mix(0.36, 0.16, isp) + 0.1 * d.tone, on), height=max(0.4 * moss.height, s.height), emissive=("#ff9a40" * isp * (1 - s.tn).clamp() * 2.4 + "#40ffd0" * on * (1 - isp) * s.rt.smoothstep(0.9, 1) * 1.5) * glow))
