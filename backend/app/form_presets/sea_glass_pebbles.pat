# Sea glass, 16 cm across: frosted beach glass tumbled by the surf, green, brown, white and rare blue pieces, salt bloom
frost = 0.6        # frosting
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def bits(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(2):
                q = 712 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                an2 = atan2(b, a)
                n = 3 + floor(2.2 * rnd(u, v, q + 5))
                sz = 0.62 * (0.7 + 0.45 * rnd(u, v, q + 6)) * (1 - 0.075 * cos(an2 * n + 6 * rnd(u, v, q + 7)) - 0.02 * cos(an2 * 5 + 6 * rnd(u, v, q + 8)))
                d = hypot(a, b * (1 + 0.4 * rnd(u, v, q + 9))) / sz
                if d < 1:
                    t = 1 - d
                    h = 0.06 + 0.5 * z + 0.3 * sqrt(sqrt(1 - d * d)) + 0.24 * (rnd(u, v, q + 10) - 0.5) * a + 0.24 * (rnd(u, v, q + 11) - 0.5) * b
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = bits()
hue  = ramp(tile_random(p.id, seed=721).value, [(0, "#4f9a72"), (0.28, "#dfe6e0"), (0.52, "#8d5a2c"), (0.7, "#8ec5bd"), (0.86, "#a9b85a"), (0.94, "#2f62a8")], interpolation="constant")
pit  = scatter(count=2600, size=0.003, scale=(0.2, 1), outline="natural", seed=729)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=740)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=747)
material(relief=0.05, tile_size=0.16, base=surface(albedo=(mix(mix(hue * (0.8 + 0.4 * p.t.smoothstep(0.7, 0.0) + 0.1 * soft), "#eaf0ec", frost * (0.15 + 0.4 * fine)), "#5b4f3f", p.height.smoothstep(0.14, 0.02))) * (1 - 0.4 * vary * tile_random(p.id, seed=756).value),
    roughness=0.35 + 0.35 * frost + 0.1 * fine, height=(p.height - 0.01 * pit.height + 0.005 * fine) * (0.4 + 1.2 * depth)))
