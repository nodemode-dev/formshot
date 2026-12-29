# Paper-cut flowers, 40 cm across: stacked card blossoms with folded petals in coral, cream and plum over dark green leaves
@pixel(units=4, out="height id c_ rm fo")
def blooms(x, y):
    best, me, o_c_, o_rm, o_fo = 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(3):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 781 + q)), y - j - (0 + 1 * rnd(a0, b0, 782 + q))
                an = 6.2832 * rnd(a0, b0, 783 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 784 + q)
                n_ = 5 + floor(4 * rnd(a0, b0, 784 + q))
                sz = 0.34 + 0.32 * lf
                rr, aa = hypot(u, v), atan2(v, u)
                z = rnd(a0, b0, 785 + q)
                lf2 = k > 1.5
                hh, e, c_, fo = 0, -1, 0, 0
                for w in range(3):
                    s_ = sz * (1 - 0.28 * w)
                    t = aa * n_ / 6.2832 + 0.5 * w
                    f = abs(t - floor(t) - 0.5) * 2
                    ro = s_ * (0.62 + 0.38 * sqrt(max(1 - f * f * f, 0)))
                    if lf2 > 0.5:
                        ro = s_ * 1.35 * (1 - 0.55 * f)
                    if rr < ro and (lf2 < 0.5 or w < 1):
                        e = ro - rr
                        hh = 0.12 + 0.55 * z * (k < 1.5) + 0.16 * z * (k > 1.5) + 0.09 * w + 0.09 * rr / s_ - 0.05 * (1 - f)
                        c_ = 1 + w + 4 * lf2
                        fo = f * rr / s_
                rm = e
                if e > 0 and hh > best:
                    best, me, o_c_, o_rm, o_fo = hh, 1 + a0 + 4 * b0 + 16 * k, c_, rm, fo
    return best, me, o_c_, o_rm, o_fo
folds = 0.6        # sharpness of the folds
s    = blooms()
r    = tile_random(s.id, seed=786).value
card = fbm(freq=70, octaves=5, gain=0.8, seed=787)
hue  = ramp(r, [(0, "#e8694f"), (0.25, "#efe0c4"), (0.45, "#9a4468"), (0.65, "#f0a878"), (0.85, "#d8475c")], interpolation="constant")
leaf = mix("#2f6a56", "#4f8a5c", r)
isl  = (s.c_ - 4.5).smoothstep(0, 0.01)
col  = mix(hue * (0.82 + 0.1 * s.c_), leaf, isl)
col  = mix(col * (1 - 0.35 * folds * (1 - s.fo).clamp().pow(4)), "#f0ebdf", (0.012 - s.rm).smoothstep(0, 0.006) * 0.45)
material(relief=0.05, tile_size=0.4, base=surface(albedo=mix(mix("#22403c", "#2c5048", card), col * (0.88 + 0.16 * card), s.height.smoothstep(0.02, 0.05)), roughness=0.84 + 0.1 * card, height=1.0 * s.height + 0.02 * card))
