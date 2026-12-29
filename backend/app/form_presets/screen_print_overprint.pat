# Screen print overlaps, 40 cm across: large flat circles, bars and triangles in three transparent inks, darker where they cross, a thin slip of registration, dry spots
@pixel(units=3, out="height id ka kb kc")
def forms(x, y):
    best, me, o_ka, o_kb, o_kc, ka, kb, kc = 0, 0, 0, 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 3, j % 3
            for k in range(3):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 2011 + q)), y - j - (0 + 1 * rnd(a0, b0, 2012 + q))
                an = 6.2832 * rnd(a0, b0, 2013 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 2014 + q)
                kd = floor(3 * rnd(a0, b0, 2014 + q))
                sz = 0.36 + 0.3 * lf
                e = sz - hypot(u, v)
                if kd == 1:
                    e = 0.16 - abs(v) - 0.0
                    e = min(e, sz * 1.5 - abs(u))
                if kd == 2:
                    e = min(min(v + 0.45 * sz, 0.75 * sz - 0.5 * v - 0.866 * u), 0.75 * sz - 0.5 * v + 0.866 * u)
                if e > 0:
                    if k == 0:
                        ka = 1
                    elif k == 1:
                        kb = 1
                    else:
                        kc = 1
                hh = 0
                if e > 0 and hh > best:
                    best, me, o_ka, o_kb, o_kc = hh, 1 + a0 + 3 * b0 + 9 * k, ka, kb, kc
    return 0, 1, ka, kb, kc
slip = 0.4         # misregistration
s    = forms()
tooth = fbm(freq=80, octaves=4, gain=0.8, seed=2017)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=2018)
mesh = tiles(count=(64, 64), gap=0.0022, bevel=0.001, seed=2019).height
def film(m, sh, seed):
    return m.offset(shift=(sh * 0.012 * slip, 0.008 * slip * sh)).smoothstep(0.4, 0.6) * (fbm(freq=40, octaves=4, gain=0.8, seed=seed) + 0.5 * soft - 0.44).smoothstep(0, 0.06)
a, b, c = film(s.ka, 1, 2020), film(s.kb, -1, 2021), film(s.kc, 0.4, 2022)
paper = mix("#e8e2d4", "#f0ebe0", tooth)
col  = paper * mix("#ffffff", "#f2b72c", a * 0.95) * mix("#ffffff", "#e8635a", b * 0.93) * mix("#ffffff", "#4f9ccc", c * 0.93)
on   = max(a, max(b, c))
material(relief=0.0008, tile_size=0.4, base=surface(albedo=col + 0.012, roughness=0.74 - 0.2 * on + 0.08 * tooth, height=0.4 * tooth + 0.2 * (a + b + c) + 0.03 * mesh * on))
