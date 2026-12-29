# Rain on water, 1.6 m across: rings spreading from every drop and crossing each other on a dark pond, little crowns in the middle
@pixel(units=6, out="h drop")
def ring(x, y):
    h, drop = 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 6, gy % 6
            dx = x - gx - 0.5 - 0.9 * (rnd(a, b, 95) - 0.5)
            dy = y - gy - 0.5 - 0.9 * (rnd(a, b, 96) - 0.5)
            q, w = rnd(a, b, 97), rnd(a, b, 98)
            t = 0.0 + 6.283 * (rnd(a, b, 99) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 6
            for m in range(2):
                s = 0.16 + 0.62 * rnd(a + 9 * m, b, 91)
                ox, oy = dx + 0.5 * m * (rnd(a, b + 9 * m, 92) - 0.5), dy + 0.5 * m * (rnd(a + 9 * m, b, 93) - 0.5)
                e = hypot(ox, oy)
                d = (e - s) / 0.05
                if d < 1.4 and d > -7 and (m == 0 or w > 0.5):
                    h += cos(3.5 * d) * exp(-abs(d) * 0.55) * (1 - 0.95 * s) * smoothstep(d, 1.4, 0.5)
                drop = max(drop, smoothstep(e, 0.045, 0.01) * smoothstep(s, 0.36, 0.3))
    return h, drop
rain = 0.6         # height of the rings
r    = ring()
sw   = fbm(freq=4, octaves=2, gain=0.4, seed=101)
soft = fbm(freq=3, octaves=6, gain=0.6, seed=102)
col  = ramp(soft, [(0.3, "#2a3335"), (0.55, "#3a484a"), (0.75, "#4d5d5c")])
li   = (r.h * 0.6).clamp()
material(relief=0.02, tile_size=1.6, base=surface(albedo=mix(col, "#a8bcc0", (li * 0.6 + r.drop * 0.6).clamp()), roughness=0.04, height=0.3 * sw + 0.4 * rain * r.h + 0.3 * r.drop))
