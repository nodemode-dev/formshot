# Cucumber slices, 20 cm across: shingled rows of cool green rounds, three seed chambers, dark peel cut in stripes
wet  = 0.6         # wetness
depth = 0.5        # depth of the relief
@pixel(units=5, out="height id d s")
def rows(x, y):
    best, me, dd, ss = 0, 0, 1, 0
    for m in range(3):
        j = floor(y) + m - 1
        w0 = x * 2
        for n in range(6):
            i = floor(w0) + n - 2
            u, v = i % 10, j % 5
            cx, cy = (i + 0.5) / 2 + 0.06 * (rnd(u, v, 819) - 0.5), j + 0.5 + 0.08 * (rnd(u, v, 830) - 0.5)
            px, py = x - cx, y - cy
            r = hypot(px, py) / (0.53 + 0.03 * rnd(u, v, 837))
            if r < 1:
                h = 0.45 - 0.55 * px + 0.02 * rnd(u, v, 846) + 0.05 * smoothstep(r, 1, 0.95)
                if h > best:
                    best, me, dd, ss = h, 1 + u + 10 * v, r, atan2(py, px) + 6.2832 * rnd(u, v, 854)
    return best, me, dd, ss
p    = rows()
@pixel(units=5, out="cham seed")
def inside(x, y):
    f = 0.5 + 0.5 * cos(p.s * 3)
    c = smoothstep(p.d, 0.3 + 0.36 * f, 0.2 + 0.36 * f) * smoothstep(f + p.d * 0.8, 0.24, 0.5)
    w = p.s * 5.4
    k = floor(w)
    e = hypot((w - k - 0.5) / 5.4 * p.d / 0.035, (p.d - 0.44 - 0.08 * rnd(k, p.id, 7)) / 0.11)
    return c, smoothstep(e, 1.05, 0.7) * c
q    = inside()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=865)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=872)
flesh = mix("#cfdf9f", "#ecf0cc", 0.5 * soft + 0.5 * fine)
col  = mix(mix(flesh, "#b3cc7c", q.cham * 0.7), "#f0ecca", q.seed * 0.85)
col  = mix(col, "#a4c268", p.d.smoothstep(0.78, 0.92) * 0.7)
col  = mix(col, mix("#2d5226", "#4d7a35", p.s.sin() * 0.5 + 0.5), p.d.smoothstep(0.945, 0.965))
material(relief=0.03, tile_size=0.2, base=surface(albedo=mix("#33531f", col, p.height.smoothstep(0, 0.06)),
    roughness=0.42 - 0.34 * wet + 0.1 * fine, height=(p.height - 0.02 * q.cham + 0.03 * q.seed) * (0.4 + 1.2 * depth)))
