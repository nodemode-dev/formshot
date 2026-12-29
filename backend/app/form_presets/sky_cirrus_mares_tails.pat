# Mares tails, 1000 m across: high ice clouds combed into long white hooks and silk threads on deep blue
@pixel(units=4, out="d")
def tail(x, y):
    d = 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 4, gy % 4
            dx = x - gx - 0.5 - 0.8 * (rnd(a, b, 34) - 0.5)
            dy = y - gy - 0.5 - 0.8 * (rnd(a, b, 35) - 0.5)
            q, w = rnd(a, b, 36), rnd(a, b, 37)
            t = 0.0 + 6.283 * (rnd(a, b, 38) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 4
            L = 0.9 + 0.4 * q
            s = (dx + 0.45) / L
            if s > 0 and s < 1:
                c = 0.32 * (1 - s) ** 3 * (1 if w > 0.35 else -0.6) + 0.12 * s * (q - 0.5)
                g = dy - c + 0.03 * noise(x, y, 0.5, 0.3, 31)
                wd = 0.02 + 0.2 * s ** 0.8
                f = g / wd
                if abs(f) < 1:
                    st = 0.5 + 0.5 * noise(s * 2 + a, f * 0.9 + b, 0.9, 0.09, 32) + 0.35 * noise(s * 3 + b, f * 0.9 + a, 0.5, 0.035, 33)
                    d = max(d, (1 - f * f) * (1 - s) ** 0.8 * smoothstep(s, 0, 0.06) * st * (0.6 + 0.5 * w))
    return d
f = vec2(fbm(freq=2, octaves=4, gain=0.5, seed=41) - 0.5, fbm(freq=2, octaves=4, gain=0.5, seed=42) - 0.5)
thick_ = 0.5       # how dense the threads are
t    = warp(tail(), by=f, amount=0.05)
v    = warp(aniso_noise(scale=(3, 30), octaves=6, gain=0.6, seed=43), by=f, amount=0.28)
v2   = warp(aniso_noise(scale=(6, 120), octaves=3, gain=0.6, seed=44), by=f, amount=0.26)
big  = fbm(freq=2, octaves=4, gain=0.5, seed=45)
veil = (v - 0.5 + 0.5 * (big - 0.5)).smoothstep(0, 0.4) * (0.5 + 0.6 * v2)
cl   = (t * 1.1 + 0.55 * veil * (0.4 + thick_)).clamp()
sky  = ramp(big, [(0.3, "#27568f"), (0.7, "#4579b0")])
material(relief=0.006, tile_size=1000, base=surface(albedo=mix(sky, "#f0f0ee", cl.pow(0.85)), roughness=0.92, height=0.6 * cl))
