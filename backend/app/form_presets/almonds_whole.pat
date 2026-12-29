# Whole almonds, 12 cm across: brown-skinned kernels heaped every way, pointed at one end, long wrinkles, dusty skins
wrinkle = 0.5      # depth of the wrinkles
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def kernels(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(2):
                q = 914 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                w = 0.4 * (1 - 0.42 * clamp(a / 0.7, -0.2, 1)) * sqrt(max(1 - (a / 0.72) ** 2, 0)) + 0.0001
                if abs(b) < w:
                    s = b / w
                    t = 0.5 + 0.5 * sin(s * 13 + 1.6 * sin(a * 7 + 9 * rnd(u, v, q + 5)))
                    h = 0.08 + 0.5 * z + 0.36 * sqrt(1 - s * s) * sqrt(sqrt(max(1 - (a / 0.72) ** 2, 0))) + 0.18 * (rnd(u, v, q + 6) - 0.5) * a
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = kernels()
r    = tile_random(p.id, seed=925).value
d    = fine_detail(id=p.id, size=0.02, specks=0.4, pits=0.2, seed=932)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=941)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=949)
col  = ramp(0.5 * r + 0.3 * soft + 0.3 * p.t, [(0.1, "#7a4423"), (0.5, "#a4683a"), (0.95, "#c69160")]) * (0.55 + 0.9 * d.tone)
material(relief=0.055, tile_size=0.12, base=surface(albedo=(mix(col, "#2f1b10", p.height.smoothstep(0.22, 0.04))) * (1 - 0.4 * vary * tile_random(p.id, seed=960).value),
    roughness=0.66 + 0.15 * fine, height=(p.height + 0.05 * wrinkle * p.t + 0.012 * d.height) * (0.4 + 1.2 * depth)))
