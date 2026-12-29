# Star anise, 12 cm across: eight-pointed brown pods heaped up, split boats each holding a polished seed
woody = 0.5        # wrinkled wood of the pods
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t")
def stars(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(1):
                q = 358 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                d = hypot(a, b)
                if d < 0.86:
                    an2 = atan2(b, a)
                    n = round(an2 * 1.27324)
                    da = an2 - n / 1.27324
                    l, w = d * cos(da), d * sin(da)
                    ln = 0.6 + 0.24 * rnd(n + 9, u + 5 * v, q + 9)
                    hw = 0.15 * max(sin(3.1416 * clamp(l / ln, 0, 1) ** 0.8), 0) ** 0.75
                    if abs(w) < hw or d < 0.09:
                        s = w / max(hw, 0.02)
                        sl = smoothstep(abs(w), 0.05, 0.03) * smoothstep(l, 0.14, 0.2) * smoothstep(l, ln - 0.08, ln - 0.18)
                        e = 1 - ((l - ln * 0.52) / 0.13) ** 2 - (w / 0.055) ** 2
                        t = sl
                        h = 0.08 + 0.5 * z + 0.24 * sqrt(max(1 - s * s, 0)) + 0.05 * (1 - d) - 0.18 * sl + 0.14 * (rnd(u, v, q + 6) - 0.5) * a + 0.14 * (rnd(u, v, q + 7) - 0.5) * b
                        if e > 0:
                            t = 2
                            h += 0.17 * sqrt(e)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = stars()
r    = tile_random(p.id, seed=368).value
d    = fine_detail(id=p.id, size=0.02, specks=0.3, pits=0.3, cracks=0.3, seed=378)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=388)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=398)
sd   = (p.t - 1.5).smoothstep(0, 0.02)
wood = ramp(0.4 * r + 0.4 * soft + 0.2 * fine, [(0.1, "#5a2f1a"), (0.5, "#84492a"), (0.9, "#ab6e42")]) * (0.55 + 0.9 * d.tone)
material(relief=0.06, tile_size=0.12, base=surface(albedo=(mix(mix(mix(wood, "#b98a5a", p.t.clamp() * 0.5), "#6b3216", sd), "#402a1d", p.height.smoothstep(0.17, 0.03))) * (1 - 0.4 * vary * tile_random(p.id, seed=408).value),
    roughness=mix(0.75, 0.12, sd), height=(p.height + 0.03 * woody * d.height * (1 - sd)) * (0.4 + 1.2 * depth)))
