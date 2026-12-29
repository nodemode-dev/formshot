# Toon bones, 1 m across: fat cartoon bones with knobbly ends heaped every which way, cream with soft violet shade, small cracks
@pixel(units=5, out="height id rm sd")
def bones_(x, y):
    best, me, o_rm, o_sd = 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            a0, b0 = i % 5, j % 5
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 421 + q)), y - j - (0 + 1 * rnd(a0, b0, 422 + q))
                an = 6.2832 * rnd(a0, b0, 423 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 424 + q)
                sz = 0.5 + 0.22 * lf
                d1 = hypot(u - sz, v - 0.12) - 0.16
                d2 = hypot(u - sz, v + 0.12) - 0.16
                d3 = hypot(u + sz, v - 0.12) - 0.16
                d4 = hypot(u + sz, v + 0.12) - 0.16
                sf = max(abs(v) - 0.095 - 0.05 * (u / sz) ** 2, abs(u) - sz)
                e = -min(min(min(d1, d2), min(d3, d4)), sf)
                z = rnd(a0, b0, 425 + q)
                hh = 0.15 + 0.5 * z + 1.5 * sqrt(max(0.0256 - (0.16 - min(e, 0.16)) ** 2, 0))
                rm = e
                sd = v
                if e > 0 and hh > best:
                    best, me, o_rm, o_sd = hh, 1 + a0 + 5 * b0 + 25 * k, rm, sd
    return best, me, o_rm, o_sd
aged = 0.3         # yellowed with age
s    = bones_()
r    = tile_random(s.id, seed=426).value
brush = warp(fbm(freq=10, octaves=3, gain=0.45, seed=427), amount=0.03, freq=8, seed=428)
hh   = s.height
lit  = (hh - hh.offset(shift=(0.008, 0.012)))
col  = mix(mix("#e2d3b4", "#eee3cb", r), "#c9a468", aged * 0.6 * r)
col  = mix(col, "#9a86a8", (0.035 - lit - 0.25 * (brush - 0.5)).smoothstep(0, 0.02) * 0.6)
col  = mix(col, "#f0eee4", (lit - 0.06).smoothstep(0, 0.02) * 0.7)
col  = mix(col, "#6d5474", (0.022 - s.rm).smoothstep(0, 0.01) * 0.8)
crk  = crack_line(count=(7, 7), start=(0.3, 0.3), end=(0.6, 0.6), chance=0.3, width=0.004, wiggle=0.4, branches=1, rough=0, seed=429).depth.smoothstep(0.2, 0.5)
material(relief=0.09, tile_size=1.0, base=surface(albedo=mix("#3f3248", mix(col, "#7d6272", crk * 0.7), s.height.smoothstep(0.02, 0.12)), roughness=0.68 + 0.1 * brush, height=s.height - 0.03 * crk))
