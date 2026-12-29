# Raspberries, 10 cm across: heaped berries built of tiny drupelets, downy bloom, fine hairs, some showing the hollow
bloom = 0.5        # pale bloom
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t s")
def berries(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(2):
                q = 626 + 20 * k
                dx, dy = x - i - 0.5 - 0.8 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                w = 0.5 * (1 - 0.22 * clamp(a / 0.6, -0.3, 1))
                d = hypot(a / 0.62, b / w)
                if d < 1:
                    g, c = 0.168, 0.145
                    rx, ry = asin(clamp(a / 0.63, -1, 1)) * 0.52, asin(clamp(b / w, -1, 1)) * 0.42
                    jj = floor(ry / c)
                    ii = rx / g - 0.5 * (jj % 2)
                    fx, fy = (ii - floor(ii) - 0.5) * g, (ry / c - jj - 0.5) * c
                    bd = sqrt(max(1 - (hypot(fx, fy) / 0.1) ** 2, 0))
                    t = bd
                    s = rnd(floor(ii), jj, q + 6 + u + 5 * v)
                    h = 0.06 + 0.42 * z + 0.4 * sqrt(1 - d * d) + 0.12 * bd
                    if rnd(u, v, q + 5) > 0.75:
                        c2 = hypot(a + 0.2, b)
                        h -= 0.45 * smoothstep(c2, 0.24, 0.15)
                        t = mix(t, 0, smoothstep(c2, 0.24, 0.15))
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = berries()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=634)
hair = scratches(count=700, length=(0.008, 0.028), width=0.0009, angle_spread=180, curve=0.6, seed=645)
col  = ramp(0.6 * p.t + 0.25 * p.s + 0.2 * soft, [(0.1, "#7a1026"), (0.5, "#bd2443"), (0.95, "#e0607a")])
material(relief=0.06, tile_size=0.1, base=surface(albedo=(mix(mix(mix(col, "#eeb9c0", p.t.smoothstep(0.55, 1) * bloom * 0.6), "#e8c9a4", hair * 0.6), "#40091a", p.height.smoothstep(0.22, 0.03))) * (1 - 0.4 * vary * tile_random(p.id, seed=652).value),
    roughness=0.42 + 0.2 * bloom * p.t, height=(p.height + 0.01 * hair) * (0.4 + 1.2 * depth)))
