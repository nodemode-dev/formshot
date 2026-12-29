# Botanical plaster cast, 50 cm across: raised impressions of real leaves and grasses in fine white plaster, ribs and veins crisp, air bubbles, soft grey washes in the hollows
@pixel(units=4, out="height id vn")
def frond(x, y):
    best, me, o_vn = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2301 + q)), y - j - (0 + 1 * rnd(a0, b0, 2302 + q))
                an = 6.2832 * rnd(a0, b0, 2303 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2304 + q)
                sz = 0.62 + 0.3 * lf
                kd = k == 1
                t = u / sz * 0.5 + 0.5
                vv = v + 0.12 * sin(u * 2.5) * (1 - 2 * (lf > 0.5))
                hh, e, vn = 0, -1, 0
                if t > 0 and t < 1:
                    if kd:
                        s_ = (t - abs(vv) * 0.55 / sz) * 9
                        g = s_ - floor(s_)
                        w_ = 0.42 * sz * sin(3.1416 * t ** 0.7) ** 0.8
                        p_ = 0.5 - abs(g - 0.5)
                        th = 0.42 * (1 - (abs(vv) / max(w_, 0.01)) ** 2)
                        e = max(min(w_ - abs(vv), (th - abs(g - 0.5)) * 0.1), 0.02 - abs(vv))
                        vn = smoothstep(abs(g - 0.5), 0.07, 0.02) * (abs(vv) < w_)
                    else:
                        w_ = 0.34 * sz * sin(3.1416 * t ** 0.75)
                        e = w_ - abs(vv) + 0.012 * sin(t * 60)
                        s_ = (t - abs(vv) * 0.6 / sz) * 8
                        vn = smoothstep(abs(s_ - floor(s_) - 0.5), 0.1, 0.03)
                    vn = max(vn, smoothstep(abs(vv), 0.022, 0.008))
                    hh = 0.3 + 0.16 * rnd(a0, b0, 2304 + q) + 0.14 * smoothstep(e, 0, 0.05) + 0.1 * vn * smoothstep(e, 0.0, 0.03)
                if t > -0.25 and t <= 0.02 and abs(vv) < 0.02:
                    hh, e = 0.42, 1
                if e > 0 and hh > best:
                    best, me, o_vn = hh, 1 + a0 + 4 * b0 + 16 * k, vn
    return best, me, o_vn
wash = 0.5         # grey wash left in the hollows
s    = frond()
fine = fbm(freq=60, octaves=5, gain=0.75, seed=2305)
soft = fbm(freq=5, octaves=6, gain=0.6, seed=2306)
bub  = scatter(count=300, size=0.004, scale=(0.2, 1), softness=1, seed=2307).height
vfin = worley(scale=110, bend=0.4, seed=2308).border
on   = s.height.smoothstep(0.02, 0.1)
hh   = mix(0.2 + 0.05 * soft, s.height + 0.03 * vfin * on, on) - 0.1 * bub
low  = (1 - cavity(hh, radius=0.012, strength=8)).clamp()
col  = mix("#dcd8ce", "#eeebe3", 0.6 * soft + 0.4 * fine)
material(relief=.03, tile_size=0.5, base=surface(albedo=mix(col, "#8f8a80", (low * 1.2 + 0.25 * bub).clamp() * wash), roughness=0.86 + 0.06 * fine, height=hh + 0.015 * fine))
