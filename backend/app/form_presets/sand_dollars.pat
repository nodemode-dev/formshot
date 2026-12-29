# Sand dollars, 35 cm across: flat bleached discs pricked with a five-petal flower, half buried in fine beach sand
buried = 0.4       # sand lying over them
@pixel(units=4, out="disc petal id e")
def coins(x, y):
    best, pt, me, ed = 0, 0, 0, 0
    for g in range(25):
        i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
        u, v = i % 4, j % 4
        dx, dy = x - i - rnd(u, v, 2401), y - j - rnd(u, v, 2402)
        s = 0.3 + 0.24 * rnd(u, v, 2403)
        th = atan2(dy, dx) + 6 * rnd(u, v, 2404)
        d = hypot(dx, dy) / s * (1 + 0.015 * cos(5 * th))
        if d < 1:
            z = 0.3 + 0.35 * (1 - d * d) * 0.8 + 0.12 * smoothstep(d, 1, 0.9) + 0.35 * rnd(u, v, 2405)
            if z > best:
                q = th / 1.25664
                q = (q - floor(q) - 0.5) * 1.25664
                l, a = d * cos(q), abs(d * sin(q))
                w = 0.115 * sqrt(max(sin(3.14159 * clamp((l - 0.06) / 0.56, 0, 1)), 0))
                rim = smoothstep(abs(a - w), 0.024, 0.01) * (l > 0.06) * (l < 0.62)
                pr = 0.55 + 0.45 * cos(l * 130)
                best, pt, me, ed = z, max(rim * pr, smoothstep(d, 0.05, 0.02)), 1 + u + 4 * v, d
    return best, pt, me, ed
c    = coins()
r    = tile_random(c.id, seed=2411).value
sand = fine_detail(size=0.01, specks=0.9, pits=0.3, seed=2412)
dune = fbm(freq=4, octaves=5, gain=0.55, seed=2413)
gran = fbm(freq=100, octaves=4, gain=0.9, seed=2414)
disc = mix("#cfc6b4", "#efeade", 0.5 * r + 0.4 * gran)
disc = mix(disc, "#8f836f", c.petal * 0.8)
beach = mix("#b89a70", "#e2cba2", 0.7 * sand.tone + 0.3 * dune)
bank = 0.3 + (0.35 * buried + 0.12) * dune.smoothstep(0.3, 0.75) * 1.6 + 0.05 * sand.height
on   = (c.disc - bank).smoothstep(0, 0.02)
material(relief=0.045, tile_size=0.35, base=surface(albedo=mix(beach, disc, on), roughness=0.9, height=max(bank, c.disc - 0.06 * c.petal) + 0.02 * gran))
