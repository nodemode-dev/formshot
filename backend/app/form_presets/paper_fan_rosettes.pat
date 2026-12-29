# Paper fan rosettes, 60 cm across: pleated paper rounds of three sizes in party colours overlapping, button centres, sharp folds
sharp = 0.5        # sharpness of the pleats
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id a b t s")
def fans(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 4, j % 4
            for k in range(2):
                q = 101 + 20 * k
                dx, dy = x - i - 0.5 - 0.9 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                an2 = atan2(b, a) / 6.2832
                sz = 0.42 + 0.4 * rnd(u, v, q + 5)
                np = 18 + 6 * floor(3 * rnd(u, v, q + 6))
                f = abs(2 * fract(an2 * np) - 1)
                d = hypot(a, b) / (sz * (0.94 + 0.06 * f))
                if d < 1:
                    t = f
                    s = d
                    h = 0.08 + 0.62 * z + 0.22 * f * smoothstep(d, 0.05, 0.9) + 0.1 * (1 - d)
                    if d < 0.19:
                        h = 0.08 + 0.62 * z + 0.24
                        t = -1
                if h > best:
                    best, me, pa, pb = h, 1 + u + 4 * v + 16 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = fans()
hue  = ramp(tile_random(p.id, seed=109).value, [(0, "#e25b5b"), (0.16, "#f0b44c"), (0.32, "#5bb3ae"), (0.48, "#ece2cf"), (0.62, "#3f6a94"), (0.78, "#e594a4"), (0.9, "#8cb465")], interpolation="constant")
fine = fbm(freq=110, octaves=4, gain=0.9, seed=120)
fib  = scratches(count=3000, length=(0.004, 0.016), width=0.0009, angle_spread=180, curve=0.5, seed=127)
band = (p.s - 0.62).smoothstep(0, 0.01) * (0.72 - p.s).smoothstep(0, 0.01) * (tile_random(p.id, seed=136).value - 0.5).smoothstep(0, 0.01)
but  = (-1 * p.t).clamp()
material(relief=0.05, tile_size=0.6, base=surface(albedo=(mix(mix(mix(hue * (0.8 + 0.2 * p.t.clamp() + 0.08 * fine), "#f0ece2", band), "#efe6d2", but), "#4a3b3b", p.height.smoothstep(0.08, 0.0))) * (1 - 0.4 * vary * tile_random(p.id, seed=144).value),
    roughness=0.82 + 0.08 * fine, height=(p.height * (0.8 + 0.4 * sharp) + 0.004 * fib) * (0.4 + 1.2 * depth)))
