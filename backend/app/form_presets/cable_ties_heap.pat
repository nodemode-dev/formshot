# Cable ties, 16 cm across: nylon zip ties in black, white and colours lying across each other, ratchet teeth and square heads
teeth = 0.5        # depth of the teeth
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t")
def ties(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(2):
                q = 869 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                b2 = b + 0.12 * (rnd(u, v, q + 5) - 0.5) * a * a
                e = min(1.7 - abs(a), 0.075 - abs(b2))
                hd = -box(a - 1.6, b2, 0.14, 0.13, 0.03)
                if e > 0 or hd > 0:
                    h = 0.05 + 0.66 * z + 0.08 * (rnd(u, v, q + 6) - 0.5) * a
                    if hd > 0:
                        h += 0.17 - 0.12 * smoothstep(max(abs(a - 1.6) / 0.05, abs(b2) / 0.085), 1.05, 0.9)
                    else:
                        t = smoothstep(abs(b2), 0.05, 0.042) * (a > -1.2)
                        h += 0.05 * smoothstep(e, 0, 0.02) - 0.025 * t * fract(a * 26)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = ties()
hue  = ramp(tile_random(p.id, seed=880).value, [(0, "#3b3c40"), (0.33, "#e7e3d8"), (0.62, "#d33b32"), (0.72, "#e9c02e"), (0.82, "#3a7fc0"), (0.92, "#49a354")], interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=887)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=896)
material(relief=0.045, tile_size=0.16, base=surface(albedo=(mix(hue * (0.86 + 0.2 * soft), "#38383c", p.height.smoothstep(0.06, 0.0))) * (1 - 0.4 * vary * tile_random(p.id, seed=904).value),
    roughness=0.34 + 0.14 * fine, height=(p.height + 0.012 * (teeth - 0.5) * p.t + 0.003 * fine) * (0.4 + 1.2 * depth)))
