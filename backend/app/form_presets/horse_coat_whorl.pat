# Horse coat whorl, 12 cm across: chestnut hair turning in a spiral round one point on the forehead
shine = 0.6        # groomed shine
@pixel(units=38, out="height id t a")
def strands(x, y):
    best, me, tt, aa = 0, 0, 0, 0
    for p in range(2):
        for g in range(7):
            for f in range(7):
                i, j = floor(x) + g - 3, floor(y) + f - 3
                u, v = i % 38, j % 38
                cx, cy = i + rnd(u, v, p * 31 + 321), j + rnd(u, v, p * 31 + 322)
                th = atan2(cy - 38 * floor(cy / 38) - 19, cx - 38 * floor(cx / 38) - 19) + 0.75
                dx, dy = x - cx, y - cy
                t = (dx * cos(th) + dy * sin(th)) / 3.0
                c = dy * cos(th) - dx * sin(th) - 0.3 * (2 * rnd(u, v, p * 31 + 324) - 1) * t * t
                w = 0.17 * (1 - t) ** 0.5
                if t > 0 and t < 1 and abs(c) < w:
                    z = 0.15 + 0.4 * rnd(u, v, p * 31 + 325) + 0.2 * t + 0.25 * sqrt(1 - (c / w) ** 2)
                    if z > best:
                        best, me, tt, aa = z, 1 + u + 38 * v + 1444 * p, t, c / w
    return best, me, tt, aa

k    = strands()
r    = tile_random(k.id, seed=331).value
wide = fbm(freq=3, octaves=4, gain=0.5, seed=332)
under = mix("#5a2c16", "#7c4321", fbm(freq=80, octaves=4, gain=0.8, seed=333))
col  = mix("#84431f", "#c9824a", 0.45 * r + 0.3 * k.t + 0.3 * wide) * (0.65 + 0.4 * (1 - abs(k.a)))
on   = k.height.smoothstep(0.05, 0.15)
material(relief=0.018, tile_size=0.12, base=surface(albedo=mix(under, col, on), roughness=(0.65 - 0.35 * shine * k.height + 0.1 * r).clamp(), height=k.height))
