# Balloons, packed, 1.2 m across: party balloons squeezed together in bright colours, knots and highlights, thin glowing rubber
glow = 0.5         # light coming through
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t s")
def balls(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(1):
                q = 198 + 20 * k
                dx, dy = x - i - 0.5 - 0.8 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                sz = 0.64 + 0.14 * rnd(u, v, q + 5)
                a2 = a * (1 - 0.18 * clamp(a, -0.5, 0.8))
                d = hypot(a2, b * 1.12) / sz
                if d < 1:
                    t = d
                    s = smoothstep(hypot(a - sz * 0.97, b), 0.09, 0.05)
                    h = 0.1 + 0.4 * z + 0.52 * sqrt(1 - d * d)
                kn = hypot((a - sz * 1.08) / 0.09, b / 0.07)
                if kn < 1:
                    s = 1
                    h = max(h, 0.1 + 0.4 * z + 0.12 * sqrt(1 - kn * kn))
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = balls()
hue  = ramp(tile_random(p.id, seed=208).value, [(0, "#d8343f"), (0.16, "#f0b72a"), (0.32, "#3d8fd1"), (0.48, "#57ad5a"), (0.62, "#e2719f"), (0.76, "#7d5bb5"), (0.88, "#e87a2e")], interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=218)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=228)
material(relief=0.22, tile_size=1.2, base=surface(albedo=(mix(mix(hue * (0.8 + 0.25 * soft), hue + 0.18, glow * p.t.smoothstep(0.9, 0.2) * 0.6), "#33202a", p.height.smoothstep(0.25, 0.02) * 0.85)) * (1 - 0.4 * vary * tile_random(p.id, seed=238).value),
    roughness=0.1 + 0.06 * soft + 0.15 * p.s, height=(p.height + 0.002 * fine) * (0.4 + 1.2 * depth)))
