# Decoupage, 40 cm across: snipped paper flowers, leaves and little striped and spotted scraps glued all over each other, yellowed crackled varnish on top
@pixel(units=5, out="height id pt rm ky")
def scrap(x, y):
    best, me, o_pt, o_rm, o_ky = 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 5, j % 5
            for k in range(3):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2241 + q)), y - j - (0 + 1 * rnd(a0, b0, 2242 + q))
                an = 6.2832 * rnd(a0, b0, 2243 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2244 + q)
                kd = floor(4 * rnd(a0, b0, 2244 + q))
                sz = 0.42 + 0.3 * lf
                rr, aa = hypot(u, v), atan2(v, u)
                pt, in_ = 0, 0
                if kd == 0:
                    f = abs(cos(aa * 2.5))
                    e = sz * (0.55 + 0.45 * sqrt(f)) - rr
                    pt = 0.8 * smoothstep(rr, 0.2 * sz, 0.17 * sz) + 0.4 * smoothstep(f, 0.25, 0.05)
                elif kd == 1:
                    t = clamp(u / (1.3 * sz) * 0.5 + 0.5, 0, 1)
                    w_ = 0.4 * sz * sin(3.1416 * t ** 0.8)
                    e = min(w_ - abs(v), 1.3 * sz - abs(u))
                    g = t * 9 - abs(v) * 6
                    pt = 0.6 * max(smoothstep(abs(v), 0.02, 0.01), smoothstep(abs(g - floor(g) - 0.5), 0.12, 0.05))
                elif kd == 2:
                    e = min(sz * 0.95 - abs(u), sz * 0.6 - abs(v)) + 0.015 * noise(x, y, 0.15, 0.15, 2245)
                    g = u * 8
                    pt = 0.7 * (abs(g - floor(g) - 0.5) < 0.22)
                else:
                    e = sz * 0.7 - rr
                    g, w_ = u * 6, v * 6
                    pt = 0.7 * smoothstep(hypot(g - floor(g) - 0.5, w_ - floor(w_) - 0.5), 0.3, 0.24)
                hh = 0.15 + 0.7 * rnd(a0, b0, 2246 + q)
                rm = e
                ky = kd
                if e > 0 and hh > best:
                    best, me, o_pt, o_rm, o_ky = hh, 1 + a0 + 5 * b0 + 25 * k, pt, rm, ky
    return best, me, o_pt, o_rm, o_ky
aged = 0.5         # yellowing and crackle of the varnish
s    = scrap()
r, q = tile_random(s.id, seed=2247).value, tile_random(s.id, seed=2248).value
leaf = (s.ky == 1) * 1.0
hue  = mix(ramp(r, [(0, "#d87a86"), (0.2, "#e8d8b8"), (0.4, "#6a94b0"), (0.6, "#e0aa4c"), (0.8, "#b0503c")], interpolation="constant"), ramp(r, [(0, "#4f7a48"), (0.5, "#7f9a58")], interpolation="constant"), leaf)
ink  = mix(ramp(q, [(0, "#efe6d0"), (0.4, "#5a3a3c"), (0.7, "#e8c060")], interpolation="constant"), "#2f4a34", leaf)
col  = mix(hue, ink, s.pt)
col  = mix(col, "#efe8d8", (0.018 - s.rm).smoothstep(0, 0.012) * 0.75)
bg   = mix("#8a6f50", "#a88c68", fbm(freq=12, octaves=5, seed=2249))
crk  = fractures(mode="network", scale=17, width=0.0024, wiggle=0.35, branches=0.7, seed=2250).depth
soft = fbm(freq=4, octaves=6, seed=2251)
col  = mix(bg, col, s.height.smoothstep(0.02, 0.05))
col  = col * mix("#ffffff", "#e8c88c", aged * (0.5 + 0.8 * soft))
material(relief=.004, tile_size=0.4, base=surface(albedo=mix(col, "#5a4028", crk * aged * 0.7), roughness=0.16 + 0.12 * soft + 0.4 * crk, height=0.45 * s.height + 0.06 * soft - 0.12 * crk * aged))
