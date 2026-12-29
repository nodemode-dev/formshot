# Quail eggs, 12 cm across: small cream eggs piled close, blotched and speckled in chocolate, each its own pattern
speckle = 0.6      # how heavily they are marked
@pixel(units=5, out="height id mark fleck")
def heap(x, y):
    best, me, aa, ll = 0, 0, 0, 0
    for p in range(2):
        for g in range(9):
            i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
            u, v = i % 5, j % 5
            dx, dy = x - i - 0.5 * p - 0.25 - 0.3 * (rnd(u, v, 2501 + 9 * p) - 0.5), y - j - 0.5 * p - 0.25 - 0.3 * (rnd(u, v, 2502 + 9 * p) - 0.5)
            th = 6.2832 * rnd(u, v, 2503 + 9 * p)
            l, a = dx * cos(th) + dy * sin(th), dy * cos(th) - dx * sin(th)
            d = (l / 0.56) ** 2 + (a / (0.43 * (1 - 0.13 * l / 0.56))) ** 2
            if d < 1:
                z = 0.6 * sqrt(1 - d) + 0.38 * rnd(u, v, 2504 + 9 * p) + 0.05
                if z > best:
                    best, me, aa, ll = z, 1 + u + 5 * v + 25 * p, a, l
    s = 2505 + (me * 13) % 89
    return best, me, fbm(ll, aa, 0.24, 0.24, s, 4) + 0.5 * noise(ll, aa, 0.6, 0.6, s + 3), fbm(ll, aa, 0.05, 0.05, s + 7, 2)
e    = heap()
r    = tile_random(e.id, seed=2511).value
fine = fbm(freq=90, octaves=4, gain=0.8, seed=2512)
base = mix("#d9cba6", "#efe6cf", r)
big  = (e.mark - 0.42 + 0.35 * speckle).smoothstep(0, 0.05)
small = (e.fleck - 0.62 + 0.35 * speckle).smoothstep(0, 0.08)
col  = mix(base, mix("#8a6a48", "#4a3020", r), small * 0.8)
col  = mix(col, "#3a261c", big * 0.92) * (0.9 + 0.12 * fine)
on   = e.height.smoothstep(0.02, 0.12)
material(relief=0.15, tile_size=0.12, base=surface(albedo=mix("#4b3d2c", col, on), roughness=0.4 + 0.1 * fine, height=e.height))
