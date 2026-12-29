# Marker strokes, 30 cm across: broad felt-tip bars laid beside and across each other, darker where they overlap and at each end, bright translucent ink
bleed = 0.4        # how far the ink spreads
@pixel(units=6, out="ca cb cc ea")
def bars(x, y):
    ta, tb, tc, ed = 0, 0, 0, 0
    for k in range(3):
        for m in range(3):
            p, q = x, y
            if k == 1:
                p, q = y, x
            if k == 2:
                p, q = y + 0.02, x + 0.4
            j = floor(q * 1.5) + m - 1
            jj = j % 9
            ln = 1.0 + 1.6 * rnd(jj, k, 1861)
            c = 6 * rnd(jj, k + 9, 1861)
            d = p - c - 0.12 * (q - j / 1.5)
            d -= 6 * round(d / 6)
            v = q - (j + 0.5) / 1.5 - 0.05 * sin(p * 1.0472 + jj)
            w = 0.3 + 0.035 * noise(x, y, 0.08, 0.08, 1862) * bleed * 2
            e = min(ln - abs(d), w - abs(v))
            if e > 0 and rnd(jj, k + 3, 1863) > 0.2:
                g = 0.62 + 0.3 * smoothstep(e, 0.07, 0.0) + 0.25 * smoothstep(ln - abs(d), 0.35, 0.1) + 0.08 * noise(x, y, 0.9, 0.05, 1864)
                r = rnd(jj, k + 5, 1865)
                if r < 0.36:
                    ta += g
                elif r < 0.7:
                    tb += g
                else:
                    tc += g
    return ta, tb, tc, 0
s    = bars()
tooth = fbm(freq=70, octaves=4, gain=0.75, seed=1866)
paper = mix("#e9e6de", "#f0ede6", tooth)
def ink(col, m):
    return mix("#ffffff", col, (m * 0.8).clamp()) * mix("#ffffff", col, (m - 1).clamp())
material(relief=0.0008, tile_size=0.3, base=surface(albedo=paper * ink("#4fc0d8", s.ca) * ink("#f0708c", s.cb) * ink("#f4cc3c", s.cc) + 0.012, roughness=0.7 + 0.12 * tooth, height=0.6 * tooth))
