# Gouache shapes, 30 cm across: flat matt blobs, stems and half moons overlapping in clay, ink blue, blush and olive, faint brush marks and dry edges
@pixel(units=4, out="height id rm")
def blob(x, y):
    best, me, o_rm = 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            a0, b0 = i % 4, j % 4
            for k in range(2):
                q = 40 * k
                px, py = x - i - (0 + 1 * rnd(a0, b0, 1701 + q)), y - j - (0 + 1 * rnd(a0, b0, 1702 + q))
                an = 6.2832 * rnd(a0, b0, 1703 + q)
                u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                lf = rnd(a0, b0, 1704 + q)
                kd = floor(4 * rnd(a0, b0, 1704 + q))
                sz = 0.42 + 0.3 * lf
                rr, aa = hypot(u, v), atan2(v, u)
                e = sz * (1 + 0.16 * cos(2 * aa + 3 * lf) + 0.1 * cos(3 * aa + 9 * lf)) - rr
                if kd == 1:
                    e = min(sz - rr, u + 0.05)
                if kd == 2:
                    t = clamp(u / (1.25 * sz) * 0.5 + 0.5, 0, 1)
                    w_ = 0.46 * sz * sin(3.1416 * t ** 0.85)
                    g = t * 6 - abs(v) / sz * 1.6
                    e = min(min(w_ - abs(v), 1.25 * sz - abs(u)), max(abs(v) - 0.014, 0.02 * (t > 0.8)))
                    e = min(e, max(abs(g - floor(g) - 0.5) * 0.3 * sz - 0.012, 0.02 * (abs(v) > 0.8 * w_)))
                if kd == 3:
                    e = min(sz - rr, rr - 0.55 * sz) * (v > -0.1 * sz) + min(0, v + 0.1 * sz)
                e += 0.01 * noise(x, y, 0.1, 0.1, 1705)
                hh = 0.2 + 0.7 * rnd(a0, b0, 1706 + q)
                rm = e
                if e > 0 and hh > best:
                    best, me, o_rm = hh, 1 + a0 + 4 * b0 + 16 * k, rm
    return best, me, o_rm
milky = 0.5        # brush marks in the paint
s    = blob()
r    = tile_random(s.id, seed=1707).value
br   = warp(aniso_noise(scale=(12, 90), octaves=4, gain=0.65, seed=1708), amount=0.05, freq=3, seed=1709)
tooth = fbm(freq=70, octaves=4, gain=0.75, seed=1710)
soft = fbm(freq=5, octaves=5, seed=1711)
hue  = ramp(r, [(0, "#c46a4a"), (0.17, "#2f4668"), (0.34, "#e2b3a4"), (0.5, "#7a7f46"), (0.66, "#e0a840"), (0.82, "#54808a")], interpolation="constant")
col  = hue * (0.94 + milky * 0.3 * (br - 0.5) + 0.12 * (soft - 0.5) + 0.06 * tooth)
col  = mix(col, hue * 0.82, (0.015 - s.rm).smoothstep(0, 0.012) * 0.5)
on   = s.height.smoothstep(0.02, 0.05)
material(relief=0.0025, tile_size=0.3, base=surface(albedo=mix(mix("#ebe2d0", "#f0eadd", tooth), col, on), roughness=0.86 + 0.06 * tooth, height=0.6 * tooth + on * (0.2 + 0.1 * br + 0.12 * s.height)))
