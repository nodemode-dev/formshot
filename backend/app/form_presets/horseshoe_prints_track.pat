# Horseshoe prints, 1.6 m across: curved iron shoes with the frog of the hoof between, stamped along a dusty bridle path
@pixel(units=6, out="press rim")
def shoe(x, y):
    press, rim = 0, 0
    for k in range(3):
        X, Y = (x, y)
        way = 1 if rnd(k, 3, 73) > 0.5 else -1
        for i in range(-1, 2):
            n = floor(Y / 0.75) + i
            m = n % 8
            yy = (n + 0.5) * 0.75
            ph = 6.2832 * (yy / 6 + rnd(k, 1, 73))
            foot = 1 if m % 2 == 0 else -1
            cx = 6 * (k + 0.5 + 0.5 * (rnd(k, 2, 73) - 0.5)) / 3 + 0.35 * sin(ph)
            lean = 0.35 * cos(ph) * 6.2832 / 6
            dx = X - cx
            dx -= 6 * round(dx / 6)
            dy = Y - yy - 0.15 * 0.75 * (rnd(m, k, 74) - 0.5)
            t = lean + 0.35 * (rnd(m, k, 75) - 0.5)
            u, v = (dx - dy * t) * way + 0.36 * foot, (dy + dx * t) * way
            me, q = 1 + m + k * 8, rnd(m, k, 76)
            rr = hypot(u, v * 0.88 + 0.02)
            op = smoothstep(v, -0.27, -0.2)
            ir = smoothstep(abs(rr - 0.29), 0.075, 0.05) * op
            gr = smoothstep(abs(rr - 0.29), 0.02, 0.008) * op * 0.35
            fr = smoothstep(abs(u) - 0.09 * smoothstep(v, 0.14, -0.22), 0.02, -0.02) * smoothstep(v, 0.14, 0.1) * smoothstep(v, -0.3, -0.25)
            z = max(max(ir - gr, 0.35 * smoothstep(rr, 0.27, 0.2)), 0.6 * fr)
            press = max(press, z * (0.65 + 0.35 * q))
            rim = max(rim, smoothstep(rr, 0.52, 0.37))
    return press, rim
t    = shoe()
dusty = 0.5        # loose dust on the path
soft = fbm(freq=5, octaves=7, gain=0.62, seed=81)
p    = rocks(density=0.35, size=0.02, smallest=0.004, large=0.1, amount=0.6, chunky=0.5, rough=0.5, rounding=0.4, seed=82)
q    = tile_random(p.id, seed=83).value
pow_ = fbm(freq=100, octaves=5, gain=0.95, seed=84)
d    = fine_detail(size=0.02, specks=0.35, pits=0.35, seed=85)
on   = (1 - p.ground) * (1 - t.press)
earth = palette(colors=[(0, "#8c6f52"), (0.5, "#a08263"), (1, "#765b42")], size=0.16, seed=86) * (0.55 + 0.9 * d.tone)
earth = mix(earth, mix("#b59a7a", "#cbb293", pow_), dusty * soft.smoothstep(0.35, 0.65) * (1 - t.press) * 0.8)
col  = mix(earth * (1 - 0.25 * t.press), ramp(q, ["#8d857b", "#a69a8b", "#746a60"]) * (0.6 + 0.7 * d.tone), on)
material(relief=0.03, tile_size=1.6, base=surface(albedo=col, roughness=0.94, height=0.5 + 0.2 * soft + 0.13 * t.rim * (0.5 + pow_) - 0.6 * t.press + 0.25 * p.height * on + 0.04 * pow_ * dusty + 0.03 * d.height))
