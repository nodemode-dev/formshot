# Goose down, 8 cm across: weightless white clusters, fine threads reaching out from every centre
grey = 0.3         # grey down mixed in
@pixel(units=24, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(3):
        for g in range(5):
            for f in range(5):
                i, j = floor(x) + g - 2, floor(y) + f - 2
                u, v = i % 24, j % 24
                cx, cy = i + rnd(u, v, p * 31 + 1022), j + rnd(u, v, p * 31 + 1023)
                th = 6.2832 * rnd(u, v, p * 31 + 1021)
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 2.6
                c = dy * cos(th) - dx * sin(th) - 1.3 * (2 * rnd(u, v, p * 31 + 1025) - 1) * t * t
                w = 0.05 * (1 - t) ** 0.3
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 1026) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 24 * v + 576 * p, t, c / w
    return best, me, tt, aa

d    = strands()
puff = worley(scale=7, bend=0.8, seed=1031)
hill = (1 - puff.f1).clamp().smoothstep(0.1, 0.9)
r    = tile_random(puff.id, seed=1032).value
hub  = scatter(count=220, evenness=0.5, size=0.05, shape="tuft", aspect=0.03, angle_spread=360, seed=1033).height
haze = fbm(freq=50, octaves=6, gain=0.9, seed=1034)
tone = 0.4 * hill + 0.3 * d.height + 0.25 * hub + 0.2 * haze
col  = ramp(tone, [(0.1, "#94908a"), (0.4, "#cfccc6"), (0.7, "#ebe8e2"), (1, "#f0eee9")])
col  = mix(col, col * "#a9a29a", (r - 1 + grey).smoothstep(0, 0.05) * 0.8)
material(relief=0.07, tile_size=0.08, base=surface(albedo=col, roughness=0.96, height=0.6 * hill + 0.18 * d.height + 0.14 * hub + 0.1 * haze))
