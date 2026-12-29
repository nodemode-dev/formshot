# Polar cyclones, 1000 m across: crowd of blue spiral storms at the pole of a gas giant, curling arms, eyes and tangled threads between
@pixel(units=4, out="edge id u v")
def cyc(x, y):
    X = x + 0.05 * fbm(x, y, 0.5, 0.5, 248, 4)
    Y = y + 0.05 * fbm(x, y, 0.5, 0.5, 249, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 4, gy % 4
            dx = X - gx - 0.5 - 0.5 * (rnd(a, b, 241) - 0.5)
            dy = Y - gy - 0.5 - 0.5 * (rnd(a, b, 242) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 0.0 * rnd(a, b, 243)
                f2, f1, me = f1, d, 1 + a + b * 4
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
c    = cyc()
@pixel(units=4, out="v arm eye")
def spin_(x, y):
    r = hypot(c.u, c.v)
    k = rnd(c.id, 1, 251)
    t = (6 + 3 * k) * exp(-r * 2.4)
    u, v = c.u * cos(t) - c.v * sin(t), c.v * cos(t) + c.u * sin(t)
    a = atan2(c.v, c.u) + 3.4 * log(r + 0.05)
    f = noise(u + 7 * k, v, 0.16, 0.16, 252) + 0.6 * noise(u + 7 * k, v, 0.07, 0.07, 253) + 0.3 * noise(u, v + 5 * k, 0.03, 0.03, 254)
    arm = 0.5 + 0.5 * cos(a * (2 + floor(2 * k)) + 1.6 * f)
    e = smoothstep(c.edge, 0, 0.35)
    g = fbm(x, y, 0.35, 0.35, 255, 6, 0.6)
    return 0.5 + 0.5 * mix(g, f, e), mix(0.5 + 0.5 * g, arm, e * smoothstep(r, 0.75, 0.3)), smoothstep(r, 0.075, 0.03)
s    = spin_()
depth = 0.5        # contrast of the spiral arms
thr  = warp(fbm(freq=14, octaves=5, gain=0.6, mode="ridged", seed=256), amount=0.06, freq=6, octaves=3, seed=257)
val  = 0.42 * s.v + (0.2 + 0.4 * depth) * s.arm + 0.12 * thr
col  = ramp(val, [(0.15, "#233a5c"), (0.35, "#37628c"), (0.5, "#6f97b0"), (0.65, "#b9b8a4"), (0.85, "#ece3cf")])
material(relief=0.014, tile_size=1000, base=surface(albedo=mix(col, "#1f2f4c", s.eye * 0.8), roughness=0.75, height=0.7 * val - 0.25 * s.eye))
