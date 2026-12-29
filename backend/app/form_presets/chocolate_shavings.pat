# Chocolate shavings, 10 cm across: curls and flakes of milk, dark and white chocolate, fine scraper lines, brittle edges
curl = 0.5         # how tightly they curl
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def curls(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(3):
                q = 71 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                b2 = b + 0.3 * (rnd(u, v, q + 5) - 0.5) * a * a
                ln, w = 0.5 + 0.6 * rnd(u, v, q + 6), 0.11 + 0.14 * rnd(u, v, q + 7)
                e = min(ln + 0.05 * sin(b * 40) - abs(a), w - abs(b2))
                if e > 0:
                    s = b2 / w
                    hol = rnd(u, v, q + 8) > 0.5
                    pr = sqrt(1 - s * s)
                    t = 0.5 + 0.5 * sin(b2 * 150 + 4 * rnd(u, v, q + 9))
                    h = 0.1 + 0.5 * z + 0.2 * (rnd(u, v, q + 10) - 0.5) * a + (0.24 * pr if hol < 0.5 else 0.24 * (1 - pr) - 0.02)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = curls()
hue  = ramp(tile_random(p.id, seed=79).value, [(0, "#4d2e1f"), (0.45, "#85573a"), (0.86, "#ead9b8")], interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=90)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=97)
material(relief=0.05, tile_size=0.1, base=surface(albedo=(mix(hue * (0.75 + 0.3 * p.t * curl + 0.25 * soft), "#3f2a1f", p.height.smoothstep(0.24, 0.05))) * (1 - 0.4 * vary * tile_random(p.id, seed=106).value),
    roughness=0.34 + 0.2 * p.t + 0.1 * fine, height=(p.height + 0.025 * p.t * curl + 0.008 * fine) * (0.4 + 1.2 * depth)))
