# Toon straw, 1 m across: fat straws lying criss-cross in butter yellow and ochre, hollow ends, two lengths of red twine
@pixel(units=7, out="height id s1 en")
def straws(x, y):
    best, me, o_s1, o_en = 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a0, b0 = i % 7, j % 7
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 511 + q)), y - j - (0 + 1 * rnd(a0, b0, 512 + q))
                an = 1.1 * (rnd(a0, b0, 513 + q) - 0.5) + 2.0 * (rnd(a0, b0, 513 + q + 5) > 0.75)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 514 + q)
                sz = 0.9 + 0.5 * lf
                w_ = 0.11 + 0.06 * rnd(a0, b0, 514 + q)
                e = min(w_ - abs(v), sz - abs(u))
                z = rnd(a0, b0, 515 + q)
                hh = 0.1 + 0.65 * z + 0.15 * sqrt(max(1 - (v / w_) ** 2, 0))
                s1 = v / w_
                en = smoothstep(sz - abs(u), 0.09, 0.07)
                if e > 0 and hh > best:
                    best, me, o_s1, o_en = hh, 1 + a0 + 7 * b0 + 49 * k, s1, en
    return best, me, o_s1, o_en
twine = 0.5        # thickness of the twine
s    = straws()
r    = tile_random(s.id, seed=516).value
col  = ramp(r, [(0, "#d9a848"), (0.3, "#e8c465"), (0.55, "#c8923a"), (0.8, "#f0d88c")], interpolation="constant")
col  = mix(col, col * 0.7, s.s1.smoothstep(0.25, 0.32))
col  = mix(mix(col, "#f0e6b4", (0.16 - abs(s.s1 + 0.35)).smoothstep(0, 0.05) * 0.7), "#8a5a28", s.en * 0.7)
@pixel(units=6, out="t tw")
def tie(x, y):
    f = (x / 3 - floor(x / 3)) * 3 - 1.5 + 0.08 * sin(y * 2.0944)
    a = f / (0.05 + 0.16 * twine)
    t = y * 4 + a * 0.5
    return sqrt(max(1 - a * a, 0)), smoothstep(abs(t - floor(t) - 0.5), 0.2, 0.36)
t    = tie()
tm   = t.t.smoothstep(0.02, 0.15)
rope = mix("#c04a3a", "#7a2a2c", t.tw)
material(relief=0.07, tile_size=1.0, base=surface(albedo=mix(mix("#5c3c1c", col, s.height.smoothstep(0.08, 0.25)), rope, tm), roughness=0.82, height=mix(s.height, 0.85 + 0.25 * t.t - 0.08 * t.tw, tm)))
