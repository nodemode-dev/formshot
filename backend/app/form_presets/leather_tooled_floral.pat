# Tooled floral leather, 20 cm across: carved flowers with veined petals, winding stems and leaves over a dark stippled ground, saddle tan
dye = 0.7          # darkness of the background dye
@pixel(units=2, out="face line vein")
def carve(x, y):
    hi, ln, ve = 0, 0, 0
    w = y - 0.17 * sin(6.2832 * x) 
    for k in range(2):
        c = w - k - 0.5
        c = c - 2 * round(c / 2)
        s = 0.030 - abs(c)
        hi = max(hi, smoothstep(s, 0.0, 0.012))
        ln = max(ln, smoothstep(abs(s), 0.013, 0.004))
    for g in range(9):
        i, j = floor(x * 2) + g % 3 - 1, floor(y * 2) + floor(g / 3) - 1
        u, v = i % 4, j % 4
        up = 1 - 2 * (v % 2)
        cx = (i + 0.5) / 2
        cy = floor(j / 2) + 0.5 + 0.17 * sin(6.2832 * cx)
        th = -0.9 * up + 0.35 * (rnd(u, v, 2701) - 0.5) + 0.5 * cos(6.2832 * cx)
        l, a = (x - cx) * cos(th) + (y - cy) * sin(th), (y - cy) * cos(th) - (x - cx) * sin(th)
        t = l / 0.42
        if t > 0 and t < 1:
            b = 0.115 * sin(3.14159 * t ** 0.75) * (0.86 + 0.14 * abs(sin(t * 22))) - abs(a + 0.05 * sin(3.14159 * t))
            if b > -0.02:
                hi = max(hi * (b < -0.012), smoothstep(b, 0, 0.02) * (0.75 + 0.25 * smoothstep(abs(a + 0.05 * sin(3.14159 * t)), 0.0, 0.05)))
                ln = max(ln * (b < 0), smoothstep(abs(b), 0.013, 0.004))
                ve = max(ve, smoothstep(abs(sin((t * 9 - 9 * abs(a)) * 3.14159)), 0.35, 0.1) * smoothstep(b, 0.005, 0.02))
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
        cx, cy = i + 0.25 + 0.5 * (j % 2), j + 0.5 + 0.17 * (1 - 2 * (j % 2))
        dx, dy = x - cx, y - cy
        d, th = hypot(dx, dy), atan2(dy, dx) + 0.6 * (j % 2) + 0.3
        p = abs(th / 1.25664 - floor(th / 1.25664) - 0.5) * 2
        r = 0.31 * (0.80 + 0.2 * sqrt(1 - p * p)) - 0.03 * smoothstep(p, 0.25, 0)
        if d < r + 0.015:
            gap = smoothstep(p, 0.93, 1.0) * smoothstep(d, 0.07, 0.12)
            cup = 0.62 + 0.38 * smoothstep(d / r, 0.35, 0.95)
            hi = smoothstep(d, r, r - 0.02) * cup * (1 - 0.7 * gap)
            ln = max(smoothstep(abs(d - r), 0.013, 0.004), gap)
            ve = smoothstep(abs(sin(th * 25)), 0.4, 0.1) * smoothstep(d, 0.12, 0.16) * smoothstep(d, r * 0.85, r * 0.6)
            if d < 0.085:
                q = hypot(d * cos(th) * 40 - round(d * cos(th) * 40), d * sin(th) * 40 - round(d * sin(th) * 40))
                hi, ln, ve = 0.55 + 0.4 * smoothstep(q, 0.45, 0.2), smoothstep(abs(d - 0.08), 0.012, 0.004), 0
    return hi, ln, ve
c    = carve()
mat_ = worley(scale=72, jitter=0.6, seed=2711)
seed_ = (1 - 1.8 * mat_.f1).clamp()
gr   = worley(scale=110, bend=0.6, seed=2712).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2713)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2714)

on   = c.face.smoothstep(0.05, 0.3)
tan  = mix("#b06e38", "#d99f62", 0.4 * soft + 0.3 * gr + 0.35 * c.face)
ground = mix(tan * 0.8, mix("#3a2114", "#6e4526", seed_), dye)
col  = mix(ground, tan, on)
col  = mix(col, "#5a3118", max(c.line, 0.6 * c.vein) * 0.75) * (0.86 + 0.22 * fine)
material(relief=0.022, tile_size=0.2, base=surface(albedo=col, roughness=0.36 + 0.12 * fine + 0.25 * (1 - on), height=0.75 * c.face - 0.22 * c.line - 0.1 * c.vein + 0.12 * seed_ * (1 - on) + 0.02 * gr))
