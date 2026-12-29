# Kiwi slices, 24 cm across: overlapping rounds of green flesh, white hearts, rays and rings of black seeds
@pixel(units=4, out="height id r a on")
def slices(x, y):
    best, me, rr, aa = 0, 0, 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = (i + 4) % 4, (j + 4) % 4
            px, py = x - i - 0.5 - 0.35 * (rnd(u, v, 1) - 0.5), y - j - 0.5 - 0.35 * (rnd(u, v, 2) - 0.5)
            a = atan2(py, px)
            sz = 0.62 + 0.06 * sin(2 * a + 6 * rnd(u, v, 3)) + 0.08 * rnd(u, v, 4)
            r = hypot(px, py) / sz
            if r < 1:
                h = 0.15 + 0.7 * rnd(u, v, 5) + 0.1 * smoothstep(r, 1, 0.93)
                if h > best:
                    best, me, rr, aa = h, 1 + u + 4 * v, r, a
    return best, me, rr, aa, best > 0
k    = slices()
juicy = 0.7        # wetness
@pixel(units=1, out="seed ray")
def inside(x, y):
    r, a, me = k.r, k.a, k.id
    ray = 0.5 + 0.5 * cos(a * 34 + 3 * noise(x, y, 0.03, 0.03, 3))
    s = 0
    for q in range(3):
        n = 22 + 5 * q
        w = a / 6.2832 * n + rnd(me, q, 6)
        c = floor(w)
        rc = 0.36 + 0.075 * q + 0.05 * (rnd(c, q, 7) - 0.5)
        f = (w - c - 0.5) * 6.2832 * r / n
        s = max(s, smoothstep(hypot((r - rc) / 0.045, f / 0.02), 1.05, 0.8) * (rnd(c, q + 5, me) > 0.25))
    return s, ray
i    = inside()
fine = fbm(freq=60, octaves=5, gain=0.75, seed=4)
flesh = ramp(k.r, [(0, "#f1edcf"), (0.2, "#e9eabf"), (0.28, "#a9c94f"), (0.5, "#8ab832"), (0.85, "#6a9d23"), (0.95, "#8fb64a"), (1, "#7a5a35")])
flesh = mix(flesh, "#d9e6a0", i.ray * k.r.smoothstep(0.2, 0.35) * k.r.smoothstep(0.95, 0.6) * 0.5) * (0.85 + 0.3 * fine)
material(relief=0.03, tile_size=0.24, base=surface(albedo=mix("#50701c", mix(flesh, "#1d1712", i.seed), k.on), roughness=0.36 - 0.26 * juicy + 0.12 * fine, height=k.height + 0.02 * fine + 0.03 * i.seed + 0.015 * i.ray))
