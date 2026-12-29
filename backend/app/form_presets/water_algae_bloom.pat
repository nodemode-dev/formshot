# Algae bloom swirls, 900 m across: milky green plankton drawn out in curls and eddies over dark blue sea, seen from orbit
bloom = 0.6        # how much plankton
@pixel(units=6, out="a b shade")
def swirl(x, y):
    X, Y = x, y
    for k in range(2):
        for j in range(-1, 2):
            for i in range(-1, 2):
                n = 3 * (k + 1)
                s = 6 / n
                gx, gy = floor(x / s) + i, floor(y / s) + j
                m, o = gx % n, gy % n
                dx, dy = x - (gx + 0.5 + 0.5 * (rnd(m, o, 111 + k) - 0.5)) * s, y - (gy + 0.5 + 0.5 * (rnd(m, o, 113 + k) - 0.5)) * s
                r = hypot(dx, dy) / (0.62 * s)
                if r < 1:
                    t = (4.2 * (rnd(m, o, 115 + k) - 0.5) + (1.6 if rnd(m, o, 117 + k) > 0.5 else -1.6)) * (1 - r) ** 2
                    X += dx * cos(t) - dy * sin(t) - dx
                    Y += dy * cos(t) + dx * sin(t) - dy
    a = fbm(X, Y, 1.6, 0.35, 119, 6, 0.6)
    b = fbm(X + 0.2 * a, Y, 0.7, 0.12, 120, 5, 0.6)
    return 0.5 + 0.5 * a, 0.5 + 0.5 * b, 0.5 + 0.5 * fbm(X, Y, 2, 2, 121, 4)
s    = swirl()
m    = (0.6 * s.a + 0.3 * s.b + 0.45 * s.shade - 0.62 + 0.22 * bloom).smoothstep(0, 0.42)
fine = fbm(freq=70, octaves=5, gain=0.8, seed=122)
col  = ramp(m * (0.75 + 0.35 * s.b) + 0.06 * (fine - 0.5), [(0, "#1f3f5a"), (0.2, "#245c70"), (0.42, "#3a8a80"), (0.65, "#7ab68a"), (0.85, "#c2d9a4"), (1, "#e2e8c8")])
material(relief=0.004, tile_size=900, base=surface(albedo=col, roughness=0.22 + 0.25 * m, height=0.6 * m + 0.15 * fine))
