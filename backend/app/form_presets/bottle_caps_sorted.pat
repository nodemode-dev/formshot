# Plastic bottle caps, 30 cm across: screw caps heaped for recycling, ribbed rims, tops up and insides up, washed-out colours, grime
grime = 0.4        # dirt
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t s")
def caps(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(2):
                q = 456 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                d = hypot(a, b) / (0.5 + 0.06 * rnd(u, v, q + 5))
                if d < 1:
                    an2 = atan2(b, a)
                    rib = 0.5 + 0.5 * cos(an2 * 44)
                    t = rib * (d > 0.88)
                    tl = 0.22 * ((rnd(u, v, q + 6) - 0.5) * a + (rnd(u, v, q + 7) - 0.5) * b)
                    if rnd(u, v, q + 8) > 0.35:
                        h = 0.1 + 0.55 * z + tl + 0.25 * smoothstep(d, 1, 0.86) + 0.02 * t + 0.02 * smoothstep(abs(d - 0.55), 0.03, 0.01)
                    else:
                        s = smoothstep(d, 0.88, 0.8)
                        h = 0.1 + 0.55 * z + tl + 0.25 * smoothstep(d, 1, 0.94) - 0.22 * s + 0.05 * smoothstep(abs(d - 0.6), 0.04, 0.02)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = caps()
hue  = ramp(tile_random(p.id, seed=464).value, [(0, "#2f6fb0"), (0.17, "#e4e2dc"), (0.36, "#c93a33"), (0.5, "#e6b62f"), (0.63, "#4b9b57"), (0.75, "#4bb0c0"), (0.86, "#e27a35"), (0.95, "#38393c")], interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=475)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=482)
scr  = scratches(count=700, length=(0.01, 0.05), width=0.0012, angle_spread=180, curve=0.4, seed=491)
g    = (0.6 * soft + 0.4 * fine + 0.25 * p.s - 0.75 + 0.35 * grime).smoothstep(0, 0.2)
material(relief=0.06, tile_size=0.3, base=surface(albedo=(mix(mix(mix(hue * (0.85 + 0.15 * soft - 0.15 * p.t), "#6d6251", g * 0.55), "#ded9d0", scr * 0.35), "#262422", p.height.smoothstep(0.16, 0.03))) * (1 - 0.4 * vary * tile_random(p.id, seed=499).value),
    roughness=0.36 + 0.3 * g + 0.15 * scr, height=(p.height + 0.004 * fine) * (0.4 + 1.2 * depth)))
