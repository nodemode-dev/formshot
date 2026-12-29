# Shagreen, 15 cm across: ray skin ground flat, close round beads of bone-white in grey dye, large pearls down the spine
@pixel(units=1, out="height id size")
def beads(x, y):
    best, me, sz = 0, 0, 0
    n = 34
    i0, j0 = floor(x * n), floor(y * n)
    for m in range(5):
        for q in range(5):
            i, j = i0 + m - 2, j0 + q - 2
            u, v = (i + n) % n, (j + n) % n
            px, py = x * n - i - 0.5 - 0.5 * (rnd(u, v, 1) - 0.5), y * n - j - 0.5 - 0.5 * (rnd(u, v, 2) - 0.5)
            mid = exp(-((((u + 0.5) / n - 0.5) / 0.12) ** 2))
            r = 0.3 + 0.18 * rnd(u, v, 3) + 0.42 * mid * (rnd(u, v, 4) > 0.8)
            d = hypot(px, py)
            if d < r:
                h = min(1.35 * sqrt(1 - (d / r) ** 2), 1) * (0.8 + 0.4 * r)
                if h > best:
                    best, me, sz = h, 1 + u + n * v, r
    return best, me, sz
b    = beads()
r    = tile_random(b.id, seed=2).value
fine = fbm(freq=100, octaves=4, gain=0.85, seed=3)
polish = 0.6       # how flat and glossy the beads are ground
on   = b.height.smoothstep(0.25, 0.7)
col  = mix(mix("#3f474b", "#5a6468", fine), mix("#b9bcb6", "#e6e4db", 0.6 * r + 0.4 * fine), on)
material(relief=0.007, tile_size=0.15, base=surface(albedo=col, roughness=mix(0.6, 0.35 - 0.22 * polish, on), height=b.height * (1 - 0.2 * polish)))
