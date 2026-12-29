# Snow leopard fur, 50 cm across: open smoke-dark rings on pale grey, long thick winter locks
rings = 0.8        # strength of the markings
@pixel(units=6, out="ring inside")
def rosettes(x, y):
    r0, r1 = 0, 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        u, v = i % 6, j % 6
        dx, dy = x - i - 0.5 - 0.35 * (rnd(u, v, 11) - 0.5) - 0.5 * (j % 2) + 0.25, y - j - 0.5 - 0.3 * (rnd(u, v, 12) - 0.5)
        th = atan2(dy, dx)
        r = 0.3 + 0.1 * rnd(u, v, 13) + 0.05 * sin(3 * th + 6 * rnd(u, v, 14)) + 0.03 * sin(5 * th + 6 * rnd(u, v, 15))
        gap = 0.5 + 0.5 * sin(4 * th + 9 * rnd(u, v, 16))
        d = hypot(dx, dy)
        r0 = max(r0, smoothstep(abs(d - r), 0.13, 0.05) * smoothstep(gap, 0.02, 0.3))
        r1 = max(r1, smoothstep(d, r, r - 0.08))
    return r0, r1
@pixel(units=34, out="height id t s")
def locks(x, y):
    best, me, tt, ss = 0, 0, 0, 0
    for k in range(5):
        for g in range(5):
            i, j = floor(x) + g - 2, floor(y / 1.5455) - k
            u, v = i % 34, j % 22
            t = (y / 1.5455 - j - rnd(u, v, 21)) / 3.2
            if t > 0 and t < 1:
                c = x - i - rnd(u, v, 22) - 0.8 * (2 * rnd(u, v, 23) - 1) * t * t
                w = 0.65 * (1 - t) ** 0.55 * smoothstep(t, -0.1, 0.2)
                if abs(c) < w:
                    z = 0.15 + 0.45 * t + 0.2 * sqrt(1 - (c / w) ** 2) + 0.2 * rnd(u, v, 24)
                    if z > best:
                        best, me, tt, ss = z, 1 + u + 34 * v, t, c
    return best, me, tt, 0.5 + 0.5 * noise(ss, tt * 2, 0.2167, 0.9, me % 97 + 21)

r    = rosettes()
f    = locks()
pull = vec2(0.2 * (f.s - 0.5), f.t - 0.5)
ring = warp(r.ring, by=pull, amount=0.016)
fill = warp(r.inside, by=pull, amount=0.016)
soft = fbm(freq=3, octaves=5, gain=0.55, seed=31)
base = ramp(0.55 * f.t + 0.35 * f.s + 0.2 * soft, [(0.1, "#8f8878"), (0.45, "#cfc9bc"), (0.9, "#eeebe2")])
col  = mix(mix(base, "#a59c8c", fill * 0.45), "#35312f", (1.3 * ring * rings).clamp())
material(relief=0.03, tile_size=0.5, base=surface(albedo=col * (0.75 + 0.3 * f.s), roughness=0.85, height=0.8 * f.height + 0.12 * f.s))
