# Rubber bands, 16 cm across: stretchy loops in natural tan, red, green and blue tangled in a heap, matt talc skin
talc = 0.4         # talc on the rubber
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t")
def bands(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(3):
                q = 382 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                l = 0.35 + 0.7 * rnd(u, v, q + 5)
                w = 0.2 + 0.3 * rnd(u, v, q + 6)
                b2 = b + 0.3 * (rnd(u, v, q + 7) - 0.5) * sin(a * 3 + 6 * rnd(u, v, q + 8))
                d = abs(hypot(max(abs(a) - l * 0.6, 0), b2 * (1 + 0.5 * a * (rnd(u, v, q + 9) - 0.5))) - w)
                th = 0.045 + 0.03 * rnd(u, v, q + 10)
                if d < th:
                    t = d / th
                    h = 0.06 + 0.72 * z + 0.1 * sqrt(1 - t * t) + 0.12 * (rnd(u, v, q + 11) - 0.5) * a + 0.08 * sin(a * 2.2 + 6 * rnd(u, v, q + 12))
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = bands()
hue  = ramp(tile_random(p.id, seed=391).value, [(0, "#c99a5f"), (0.45, "#c8453c"), (0.6, "#4c9560"), (0.74, "#3f79b5"), (0.88, "#e3bf46")], interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=399)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=410)
tc   = (0.5 * soft + 0.5 * fine - 0.6 + 0.3 * talc).smoothstep(0, 0.2)
material(relief=0.05, tile_size=0.16, base=surface(albedo=(mix(mix(hue * (0.85 + 0.2 * soft), "#e8e2d8", tc * 0.4), "#2a231d", p.height.smoothstep(0.08, 0.0))) * (1 - 0.4 * vary * tile_random(p.id, seed=417).value),
    roughness=0.55 + 0.25 * tc, height=(p.height + 0.004 * fine) * (0.4 + 1.2 * depth)))
