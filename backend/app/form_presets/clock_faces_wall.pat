# Clock faces, 1.4 m across: old enamel dials of many sizes overlapping, plain hour strokes, dots and curled hands, crackled cream, black and blue
@pixel(units=4, out="height id ink hd bz")
def clocks(x, y):
    best, me, o_ink, o_hd, o_bz = 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1111 + q)), y - j - (0 + 1 * rnd(a0, b0, 1112 + q))
                an = 6.2832 * rnd(a0, b0, 1113 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1114 + q)
                sz = 0.42 + 0.34 * lf
                rr, aa = hypot(u, v) / sz, atan2(v, u)
                e = 1 - rr
                z = rnd(a0, b0, 1114 + q)
                hh = 0.15 + 0.6 * z + 0.1 * smoothstep(rr, 0.86, 0.92) * smoothstep(rr, 1, 0.97)
                kd = floor(3 * rnd(a0, b0, 1115 + q))
                s = aa / 6.2832 * 12
                f = abs(s - round(s)) * 0.5236 * rr
                bg_ = (round(s) % 3 == 0)
                ink = smoothstep(f, 0.026 + 0.018 * bg_, 0.018 + 0.018 * bg_) * (rr < 0.74) * (rr > 0.56)
                if kd == 1:
                    ink = smoothstep(hypot(f, rr - 0.66), 0.045 + 0.025 * bg_, 0.03 + 0.025 * bg_)
                s = aa / 6.2832 * 60
                ink = max(ink, smoothstep(abs(s - round(s)) * 0.10472 * rr, 0.012, 0.005) * (rr > 0.77) * (rr < 0.83))
                ink = max(ink, smoothstep(abs(rr - 0.8), 0.036, 0.032) * smoothstep(abs(rr - 0.8), 0.024, 0.028))
                hd = 0
                for w in range(2):
                    t = 6.2832 * rnd(a0, b0, 1116 + q + w)
                    p1, p2 = (u * cos(t) + v * sin(t)) / sz, (v * cos(t) - u * sin(t)) / sz
                    ln = 0.42 + 0.26 * w
                    hd = max(hd, smoothstep(abs(p2), 0.035 * (1.2 - p1 / ln), 0.022 * (1.2 - p1 / ln)) * (p1 > -0.1) * (p1 < ln))
                    hd = max(hd, smoothstep(abs(hypot(p1 - 0.7 * ln, p2) - 0.05), 0.022, 0.012))
                hd = max(hd, smoothstep(rr, 0.07, 0.055))
                hh += 0.03 * hd
                bz = rr
                if e > 0 and hh > best:
                    best, me, o_ink, o_hd, o_bz = hh, 1 + a0 + 4 * b0 + 16 * k, ink, hd, bz
    return best, me, o_ink, o_hd, o_bz
age  = 0.5         # cracks and yellowing
s    = clocks()
r    = tile_random(s.id, seed=1118).value
crk  = fractures(mode="network", scale=26, width=0.0022, wiggle=0.3, branches=0.5, seed=1119).depth
soft = fbm(freq=6, octaves=6, seed=1120)
fine = fbm(freq=60, octaves=4, gain=0.8, seed=1121)
dk   = r.smoothstep(0.74, 0.745)
en   = mix(mix("#f0eadb", "#dcc798", (soft * 1.4 - 0.7 + 0.5 * age).clamp()), ramp(r, [(0, "#2b2b30"), (0.87, "#27497e")], interpolation="constant"), dk)
en   = mix(en, "#6a5236", crk * age * (1 - dk) * 0.6)
en   = mix(en, mix("#26262a", "#e6dfcc", dk), s.ink)
g    = (s.bz.smoothstep(0.86, 0.87) * s.height.smoothstep(0.02, 0.05)).threshold(0.5)
hand = s.hd * (1 - g)
bg   = s.height.smoothstep(0.02, 0.04)
en   = mix(en, mix("#3a4a9a", "#c89c50", dk), hand)
material(relief=0.045, tile_size=1.4, base=surface(albedo=mix(mix("#3a2c24", en, bg), mix("#b8924e", "#e0bd78", fine), g), roughness=mix(0.16 + 0.12 * soft, 0.26 + 0.15 * fine, g), height=s.height - 0.01 * crk, metallic=g))
