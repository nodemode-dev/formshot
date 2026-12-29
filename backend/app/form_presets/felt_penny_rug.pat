# Penny rug, 50 cm across: stacks of three wool felt circles sewn down with blanket stitch, primitive folk art in brick, mustard, teal and cream on black
thick = 0.6        # thickness of the felt
tone = ["#a34732", "#c9963c", "#3f6f70", "#e0d2b3", "#6d7a4c", "#7d3d4c", "#51688a"]
@pixel(units=4, out="height id color thread")
def pennies(x, y):
    v = floor(y)
    o = 0.5 * (v % 2)
    u = floor(x - o)
    dx, dy = x - o - u - 0.5, y - v - 0.5
    r, t = hypot(dx, dy) * (1 + 0.015 * sin(3 * atan2(dy, dx) + 5 * (u % 4))), atan2(dy, dx)
    who = u % 4 + 4 * v
    c, z, st, me = "#302e2e", 0.1, 0, 1
    for n in range(3):
        rr = 0.47 - 0.145 * n
        if r < rr:
            c, me = tone[floor(rnd(who, n, 401) * 6.99)], 2 + who * 4 + n
            z = 0.1 + 0.3 * (n + 1) * smoothstep(rr - r, 0, 0.02) + 0.3 * n * smoothstep(r, rr, rr - 0.001) * 0
        m = 22 - 6 * n
        f = (t / 6.2832 * m) - floor(t / 6.2832 * m) - 0.5
        w = abs(f) * 6.2832 * r / m
        if r < rr + 0.006 and r > rr - 0.055 and w < 0.009:
            st, z = 1, z + 0.09 * sqrt(max(1 - (w / 0.009) ** 2, 0))
        if abs(r - rr - 0.004) < 0.009:
            st, z = 1, 0.1 + 0.3 * n + 0.3 + 0.02
    return z, me, c, st
k    = pennies()
mat_ = fbm(freq=30, octaves=6, gain=0.8, seed=402)
fuzz = fbm(freq=170, octaves=4, gain=1.0, seed=403)
h1   = scratches(count=2200, length=(0.02, 0.09), width=0.0008, angle_spread=180, curve=1.0, seed=404)
h2   = scratches(count=1800, length=(0.02, 0.1), width=0.0008, angle_spread=180, curve=1.0, seed=405)
r    = tile_random(k.id, seed=406).value
wool = k.color * (0.62 + 0.25 * mat_ + 0.32 * fuzz + 0.12 * r)
wool = mix(mix(wool, "#d9d2c4", h1 * 0.22), k.color * 0.55, h2 * 0.25)
cord = "#e4d8bd" * (0.7 + 0.4 * fuzz)
material(relief=0.014, tile_size=0.5, base=surface(albedo=mix(wool, cord, k.thread), roughness=0.95 - 0.1 * k.thread, height=thick * k.height + 0.08 * mat_ * (1 - k.thread) + 0.05 * fuzz + 0.03 * h1))
