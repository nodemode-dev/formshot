# Silk cocoons, 15 cm across: white and golden peanut-shaped cocoons heaped in loose floss
gold = 0.35        # share of golden cocoons
floss = 0.5        # loose floss
@pixel(units=5, out="height id a l")
def heap(x, y):
    best, me, aa, ll = 0, 0, 0, 0
    for p in range(2):
        for g in range(25):
            i, j = floor(x) + g % 5 - 2, floor(y) + floor(g / 5) - 2
            u, v = i % 5, j % 5
            dx, dy = x - i - rnd(u, v, 2001 + 9 * p), y - j - rnd(u, v, 2002 + 9 * p)
            th = 6.2832 * rnd(u, v, 2003 + 9 * p)
            l, a = dx * cos(th) + dy * sin(th), dy * cos(th) - dx * sin(th)
            w = 0.36 * (1 - 0.13 * exp(-((l / 0.2) ** 2)))
            d = (abs(l) / 0.68) ** 2.4 + (a / w) ** 2
            if d < 1:
                z = 0.42 * sqrt(1 - d) + 0.5 * rnd(u, v, 2004 + 9 * p) + 0.1
                if z > best:
                    best, me, aa, ll = z, 1 + u + 5 * v + 25 * p, a, l
    return best, me, aa, ll
c    = heap()
r    = tile_random(c.id, seed=2011).value
q    = tile_random(c.id, seed=2012).value
t1   = scratches(count=1600, length=(0.05, 0.15), width=0.0012, angle_spread=180, curve=1, seed=2013)
t2   = scratches(count=500, length=(0.08, 0.3), width=0.0012, angle_spread=180, curve=1, seed=2014)
crep = fbm(freq=60, octaves=4, gain=0.8, mode="ridged", seed=2015)
silk = mix(mix("#d5cfc0", "#f0ece0", r), mix("#d9ab4f", "#eecb7a", r), (q - 1 + gold).smoothstep(0, 0.02))
col  = silk * (0.72 + 0.25 * crep + 0.12 * t1) * (0.45 + 0.55 * c.height.smoothstep(0.1, 0.5))
material(relief=0.13, tile_size=0.15, base=surface(albedo=mix(col, "#f0ede4", t2 * floss * 0.7), roughness=0.55 + 0.2 * crep, height=c.height + 0.025 * crep + 0.025 * t1 + 0.02 * t2))
