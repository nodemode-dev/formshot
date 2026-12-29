# Lollipop swirls, 30 cm across: round flat lollies with pinwheel spirals packed edge to edge, rainbow and two-colour, clear glossy sugar
@pixel(units=4, out="height id tw st rr n2")
def lollies(x, y):
    best, me, o_tw, o_st, o_rr, o_n2 = 0, 0, 0, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 831 + q)), y - j - (0 + 1 * rnd(a0, b0, 832 + q))
                an = 6.2832 * rnd(a0, b0, 833 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 834 + q)
                sz = 0.47 + 0.13 * lf
                rr, aa = hypot(u, v), atan2(v, u) / 6.2832
                e = sz - rr
                z = rnd(a0, b0, 834 + q)
                n_ = 2 + floor(3 * rnd(a0, b0, 835 + q))
                t = aa * n_ + rr / sz * (1.4 + z)
                hh = 0.2 + 0.45 * z + 0.2 * sqrt(max(1 - (rr / sz) ** 4, 0)) + 0.02 * cos(6.2832 * t * 2)
                tw = t / n_ - floor(t / n_)
                st = t * 2 - floor(t * 2)
                n2 = n_
                if e > 0 and hh > best:
                    best, me, o_tw, o_st, o_rr, o_n2 = hh, 1 + a0 + 4 * b0 + 16 * k, tw, st, rr, n2
    return best, me, o_tw, o_st, o_rr, o_n2
shine = 0.8        # glassy sugar
s    = lollies()
r    = tile_random(s.id, seed=836).value
soft = fbm(freq=9, octaves=4, seed=837)
bow  = ramp(s.tw, [(0, "#e23d46"), (0.17, "#f08a2c"), (0.34, "#f4d23c"), (0.5, "#58b04c"), (0.67, "#3f8fd4"), (0.84, "#8a58c0")], interpolation="constant")
two  = mix(ramp(r, [(0, "#e04470"), (0.4, "#38a89c"), (0.62, "#f08a3c")], interpolation="constant"), "#f0ebe0", s.st.smoothstep(0.48, 0.5) * s.st.smoothstep(1.0, 0.98))
col  = mix(two, bow, tile_random(s.id, seed=838).value.smoothstep(0.6, 0.61))
bub  = scatter(count=700, size=0.0035, scale=(0.3, 1), softness=1, seed=839)
material(relief=0.045, tile_size=0.3, base=surface(albedo=mix(mix("#d8b8c0", "#e6cdd0", soft), col * (0.9 + 0.2 * soft) + bub.height * 0.06, s.height.smoothstep(0.02, 0.06)), roughness=0.35 - 0.3 * shine + 0.12 * soft, height=s.height - 0.01 * bub.height))
