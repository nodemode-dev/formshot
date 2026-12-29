# Dry brush strokes, 50 cm across: wide brush pulled nearly empty across cream board, hairs leaving broken streaks of indigo, rust and sand, clean starts and frayed ends
@pixel(units=4, out="height id hr t")
def pull(x, y):
    best, me, o_hr, o_t = 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a0, b0 = i % 4, j % 4
            for k in range(1):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1681 + q)), y - j - (0 + 1 * rnd(a0, b0, 1682 + q))
                an = 0.35 * (rnd(a0, b0, 1683 + q) - 0.5) + 1.57 * (rnd(a0, b0, 1683 + q + 4) > 0.65)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1684 + q)
                s1, s2 = 1.15 + 0.4 * lf, 0.2 + 0.13 * rnd(a0, b0, 1684 + q)
                vv = v + 0.1 * u * u * (rnd(a0, b0, 1685 + q) - 0.5)
                hr = noise(vv + 0.5 * k, u * 0.02 + 0.31 * a0 + 0.77 * b0, 0.028, 0.22, 1686) + 0.7 * noise(vv, u * 0.03 + 0.31 * a0 + 0.77 * b0, 0.011, 0.3, 1687)
                t = (u + s1) / (2 * s1)
                load = 1.05 - 1.35 * t + 0.35 * noise(x, y, 0.5, 0.5, 1688)
                e = min(min(s1 - abs(u) + 0.2 * hr, s2 - abs(vv)) * 3, load + hr)
                hh = 0.2 + 0.6 * rnd(a0, b0, 1689 + q) + 0.05 * hr
                if e > 0 and hh > best:
                    best, me, o_hr, o_t = hh, 1 + a0 + 4 * b0 + 16 * k, hr, t
    return best, me, o_hr, o_t
wetn = 0.5         # body of the paint
s    = pull()
r    = tile_random(s.id, seed=1690).value
tooth = fbm(freq=50, octaves=5, gain=0.78, seed=1691)
on   = s.height.smoothstep(0.02, 0.05) * (tooth + 0.55 - 0.45 * s.t + 0.25 * wetn - 0.5).smoothstep(0, 0.12)
hue  = ramp(r, [(0, "#2a3a62"), (0.35, "#b0502c"), (0.6, "#d8b070"), (0.82, "#4f7a78")], interpolation="constant")
material(relief=0.004, tile_size=0.5, base=surface(albedo=mix(mix("#e2d8c4", "#efe9dc", tooth), hue * (0.88 + 0.25 * s.hr.clamp(0, 1)), on), roughness=0.78 - 0.2 * on * wetn + 0.1 * tooth, height=0.4 * tooth + on * (0.25 + 0.12 * s.hr + 0.25 * s.height * wetn)))
