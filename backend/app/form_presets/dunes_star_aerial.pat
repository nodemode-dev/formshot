# Star dunes, 1000 m across: tall sand mountains with three to five winding knife-edged arms, seen from above
@pixel(units=3, out="h")
def star(x, y):
    h = 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 3, gy % 3
            dx = x - gx - 0.5 - 0.5 * (rnd(a, b, 83) - 0.5)
            dy = y - gy - 0.5 - 0.5 * (rnd(a, b, 84) - 0.5)
            q, w = rnd(a, b, 85), rnd(a, b, 86)
            t = 0.0 + 6.283 * (rnd(a, b, 87) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 3
            n = 3 + floor(2.99 * q)
            for m in range(5):
                if m < n:
                    g = t + 6.2832 * m / n + 0.7 * (rnd(a + 5 * m, b, 81) - 0.5)
                    L = 0.5 + 0.4 * rnd(a, b + 5 * m, 82)
                    al = dx * cos(g) + dy * sin(g)
                    ac = dy * cos(g) - dx * sin(g) + 0.13 * sin(al * 6 + 6 * q) * smoothstep(al, 0, 0.4)
                    s = max(al, 0) / L
                    z = 0.62 - 0.36 * s - 2.1 * hypot(ac, min(al, 0)) - 1.4 * max(0, s - 0.9)
                    h = max(h, z)
    return h
wind = 0.5         # height of the small dunes between
s    = star()
flat_ = s.h.smoothstep(0.24, 0.02)
low  = warp(waves(shape="saw", freq=(4, 17)), amount=0.07, freq=4, octaves=4, seed=91)
rip  = warp(waves(shape="sine", freq=(33, 20)), amount=0.03, freq=6, octaves=3, seed=92)
sand = fbm(freq=100, octaves=5, gain=0.95, seed=93)
soft = fbm(freq=4, octaves=7, gain=0.62, seed=94)
h    = s.h + 0.05 * wind * low * flat_ + 0.003 * rip + 0.05 * soft
col  = mix(ramp(soft, [(0.3, "#c07a45"), (0.6, "#d3925a")]), "#d9ae7c", flat_ * 0.8) * (0.74 + 0.42 * sand)
material(relief=0.22, tile_size=1000, base=surface(albedo=col, roughness=0.93, height=h))
