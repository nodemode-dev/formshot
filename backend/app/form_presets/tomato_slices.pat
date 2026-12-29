# Tomato slices, 26 cm across: ripe red wheels overlapping, jelly chambers with yellow seeds between fleshy walls
juicy = 0.6        # wetness
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id a b t s")
def wheels(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 4, j % 4
            for k in range(1):
                q = 571 + 20 * k
                dx, dy = x - i - 0.5 - 0.5 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.5 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                an2 = atan2(b, a)
                sz = 0.64 + 0.08 * rnd(u, v, q + 5) + 0.02 * cos(an2 * 5 + 6 * rnd(u, v, q + 6))
                d = hypot(a, b) / sz
                if d < 1:
                    t, s = d, an2
                    h = 0.1 + 0.75 * z + 0.05 * smoothstep(d, 1, 0.95)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 4 * v + 16 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = wheels()
@pixel(units=4, out="jelly seed")
def inside(x, y):
    n = 4 + floor(3 * rnd(p.id, 1, 579))
    w = p.s / 6.2832 * n + rnd(p.id, 2, 5) * 0 + 0.5
    k = floor(w)
    f = w - k - 0.5
    r0 = 0.5 + 0.06 * rnd(k, p.id, 590)
    e = 1 - (f / 0.4) ** 2 * 1.0 - ((p.t - r0) / 0.3) ** 2 + 0.5 * noise(x, y, 0.18, 0.18, 597)
    j = smoothstep(e, 0.0, 0.14)
    s = 0
    for m in range(7):
        ff, rr = -0.3 + 0.1 * m, r0 + 0.32 * (rnd(m, k + 9 * p.id, 606) - 0.5)
        dx, dy = (f - ff) * 6.2832 * p.t / n, p.t - rr
        s = max(s, smoothstep(hypot(dx / 0.032, dy / 0.05), 1.05, 0.7))
    return j, s * j
q    = inside()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=614)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=625)
flesh = mix("#c8321f", "#ea6b4a", 0.5 * soft + 0.3 * fine + 0.2 * p.t)
jel  = mix("#b2310f", "#dd6a22", soft)
col  = mix(mix(flesh, jel, q.jelly * 0.85), "#ecc872", q.seed)
col  = mix(mix(col, "#eda184", p.t.smoothstep(0.22, 0.05) * 0.7), "#b01c14", p.t.smoothstep(0.94, 0.965))
material(relief=0.03, tile_size=0.26, base=surface(albedo=(mix("#6b150c", col, p.height.smoothstep(0, 0.06))) * (1 - 0.4 * vary * tile_random(p.id, seed=632).value),
    roughness=0.36 - 0.28 * juicy + 0.08 * fine + 0.1 * (1 - q.jelly) * (1 - juicy), height=(p.height - 0.03 * q.jelly + 0.035 * q.seed + 0.006 * fine) * (0.4 + 1.2 * depth)))
