# Red planet spiders, 700 m across: dark cracks branching out like spiders where polar ice bursts, black dust fans blown to one side
@pixel(units=3, out="h fan")
def spi(x, y):
    h, fan = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 3, gy % 3
            dx = x - gx - 0.5 - 0.5 * (rnd(a, b, 299) - 0.5)
            dy = y - gy - 0.5 - 0.5 * (rnd(a, b, 300) - 0.5)
            q, w = rnd(a, b, 301), rnd(a, b, 302)
            t = 0.0 + 6.283 * (rnd(a, b, 303) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 3
            s = 0.42 + 0.28 * q
            U = dx + 0.05 * noise(x, y, 0.25, 0.25, 291) + 0.02 * noise(x, y, 0.08, 0.08, 292)
            V = dy + 0.05 * noise(x, y, 0.25, 0.25, 293) + 0.02 * noise(x, y, 0.08, 0.08, 294)
            R = hypot(U, V)
            th = atan2(V, U) / 6.28318 + 0.5
            if R < s:
                for k in range(4):
                    n = 7 * 2 ** k
                    p = th * n + rnd(a + b * 3, k, 295)
                    c = floor(p)
                    g = abs(p - c - 0.5 - 0.5 * (rnd(c % n, me + 9 * k, 296) - 0.5)) * 6.28318 * R / n
                    st = s * (0.04 + 0.23 * k)
                    en = s * (0.45 + 0.55 * rnd(c % n, me + 9 * k, 297))
                    wd = 0.024 * 0.74 ** k * smoothstep(R, en, st)
                    if R > st and R < en:
                        h = max(h, smoothstep(g, wd, wd * 0.3))
                h = max(h, smoothstep(R, 0.06, 0.03))
            fx, fy = dx * 0.9 + dy * 0.43, dy * 0.9 - dx * 0.43
            if fx > 0:
                fan = max(fan, smoothstep(abs(fy) + 0.04 * noise(x, y, 0.1, 0.1, 298), 0.05 + 0.26 * fx, 0.02 * fx) * smoothstep(fx, 0.75, 0.05) * smoothstep(w, 0.2, 0.3))
    return h, fan
dust = 0.6         # dark dust on the ice
s    = spi()
soft = fbm(freq=5, octaves=8, gain=0.65, seed=311)
fine = fbm(freq=80, octaves=5, gain=0.9, seed=312)
pol  = worley(scale=26, bend=0.3, seed=313).border.smoothstep(0, 0.1)
gr   = ramp(0.6 * soft + 0.4 * fine, [(0.3, "#b98a6c"), (0.5, "#cfa488"), (0.7, "#e2c6b0")])
col  = mix(mix(gr, "#5a4038", s.fan * dust * (0.6 + 0.6 * fine)), "#6a4434", s.h * 0.8)
material(relief=0.018, tile_size=700, base=surface(albedo=col, roughness=0.9, height=0.6 + 0.25 * soft + 0.05 * pol - 0.45 * s.h + 0.04 * fine))
