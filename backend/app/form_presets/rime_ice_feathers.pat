# Rime feathers, 40 cm across: white wind-grown ice in overlapping feathers and shrimp tails, all growing into the storm
@pixel(units=8, out="h id bar sp")
def tail(x, y):
    h, id, bar, sp = 0, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 8, gy % 8
            dx = x - gx - 0.5 - 0.85 * (rnd(a, b, 143) - 0.5)
            dy = y - gy - 0.5 - 0.85 * (rnd(a, b, 144) - 0.5)
            q, w = rnd(a, b, 145), rnd(a, b, 146)
            t = 0.0 + 0.45 * (rnd(a, b, 147) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 8
            for m in range(2):
                U, V = u + 0.5 * m * (0.5 - w), v + 0.5 * m
                L, W = 0.95 + 0.25 * rnd(a + 11 * m, b, 140), 0.34 + 0.2 * rnd(a, b + 11 * m, 140)
                s = (U + L * 0.5) / L
                if s > 0 and s < 1:
                    wd = W * (s ** 0.55) * smoothstep(s, 1.03, 0.7)
                    c = abs(V + 0.05 * sin(s * 5 + 9 * q)) / (wd + 0.001)
                    if c < 1:
                        barb = (U + 0.75 * abs(V)) * 13 + 2 * noise(x, y, 0.3, 0.3, 141)
                        bb = abs(barb - floor(barb) - 0.5) * 2
                        z = 0.25 * rnd(a, b + 5 * m, 142) + 0.75 * s ** 1.3 * (1 - 0.55 * c * c) + 0.12 * bb * c - 0.05 * smoothstep(c, 0.08, 0)
                        if z > h:
                            h, id, bar, sp = z, me + 80 * m, bb, s
    return h, id, bar, sp
storm = 0.5        # how packed and icy the feathers are
f    = tail()
r    = tile_random(f.id, seed=151).value
grit = fbm(freq=110, octaves=5, gain=0.95, seed=152)
low  = f.h.smoothstep(0.45, 0.05)
col  = mix(mix("#dfe8ee", "#f0f0ee", 0.5 * grit + 0.5 * f.bar), "#8fb0c8", low * 0.75) * (0.95 + 0.05 * r)
material(relief=0.07, tile_size=0.4, base=surface(albedo=col, roughness=0.75 - 0.35 * storm * f.sp, height=f.h + 0.035 * grit))
