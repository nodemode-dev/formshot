# Packing peanuts, 30 cm across: loose fill of foam in S and shell shapes, white, mint and pink, airy pitted skins
pitted = 0.5       # pores in the foam
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def fill(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(2):
                q = 65 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                b2 = b + 0.17 * sin(a * 4.2) * (1 if rnd(u, v, q + 5) > 0.5 else 0.3)
                w = 0.25 + 0.06 * cos(a * 5.6)
                r2 = abs(a) - 0.42
                d = hypot(max(r2, 0), b2) / w if r2 > 0 else abs(b2) / w
                if d < 1:
                    t = sqrt(1 - d * d)
                    h = 0.08 + 0.5 * z + 0.36 * t + 0.16 * (rnd(u, v, q + 6) - 0.5) * a
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = fill()
hue  = ramp(tile_random(p.id, seed=72).value, [(0, "#ece9e2"), (0.55, "#bfdccb"), (0.78, "#edc3c3")], interpolation="constant")
pore = scatter(count=4200, size=0.0045, scale=(0.15, 1), softness=1, outline="natural", seed=81)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=89)
material(relief=0.085, tile_size=0.3, base=surface(albedo=(mix(hue * (0.86 + 0.16 * fine) * (1 - 0.3 * pitted * pore.height), "#6c6a66", p.height.smoothstep(0.2, 0.03))) * (1 - 0.4 * vary * tile_random(p.id, seed=100).value),
    roughness=0.85 + 0.08 * fine, height=(p.height - 0.03 * pitted * pore.height + 0.01 * fine) * (0.4 + 1.2 * depth)))
