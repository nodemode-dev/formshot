# Paper confetti, 14 cm across: round punched dots of coloured tissue and foil scattered thick over each other, some bent
bent = 0.5         # how much the dots curl
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=9, out="height id a b t")
def dots(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 9, j % 9
            for k in range(3):
                q = 62 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                d = hypot(a, b)
                sz = 0.62
                if d < sz:
                    t = rnd(u, v, q + 5)
                    h = 0.05 + 0.78 * z + 0.3 * (rnd(u, v, q + 6) - 0.5) * a + 0.3 * (rnd(u, v, q + 7) - 0.5) * b + 0.3 * bent * rnd(u, v, q + 8) * a * a + 0.02 * smoothstep(d, sz, sz - 0.08)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 9 * v + 81 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = dots()
hue  = ramp(p.t, [(0, "#e84d5b"), (0.15, "#f0c13e"), (0.3, "#46a6c9"), (0.45, "#ec88ae"), (0.6, "#69b56b"), (0.75, "#efe9dd"), (0.88, "#d9b35a")], interpolation="constant")
foil = (p.t - 0.88).smoothstep(0, 0.005)
fine = fbm(freq=110, octaves=4, gain=0.9, seed=71)
fib  = scratches(count=3000, length=(0.004, 0.016), width=0.0009, angle_spread=180, curve=0.5, seed=79)
material(relief=0.045, tile_size=0.14, base=surface(albedo=(mix(hue * (0.85 + 0.15 * fine + 0.05 * fib), "#3b2d33", p.height.smoothstep(0.12, 0.0) * 0.8)) * (1 - 0.4 * vary * tile_random(p.id, seed=90).value),
    roughness=mix(0.8, 0.28, foil), height=(p.height + 0.004 * fine) * (0.4 + 1.2 * depth), metallic=foil))
