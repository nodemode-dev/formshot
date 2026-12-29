# Corded dog coat, 40 cm across: thick felted white cords hanging side by side, lumpy and twisted
dusty = 0.4        # dust towards the ends
@pixel(units=16, out="height id a t")
def cords(x, y):
    best, me, aa, tt = 0, 0, 0, 0
    for p in range(2):
        for g in range(5):
            i = floor(x) + g - 2
            u = i % 16
            v = floor(y / 16 * 2 - rnd(u, p, 571))
            t = y / 16 * 2 - rnd(u, p, 571) - v
            q = u + 16 * p + 32 * (v % 2)
            c = x - i - 0.5 * p - 0.3 - 0.3 * rnd(q, 1, 572) - 0.45 * noise(x + 3 * u, y, 8, 5, 573 + u + 16 * p)
            w = (0.36 + 0.12 * rnd(q, 2, 574) + 0.07 * noise(x, y, 3, 0.6, 600 + q)) * (1 - 0.7 * t ** 8) * smoothstep(t, -0.02, 0.05)
            if abs(c) < w:
                z = 0.45 * rnd(q, 3, 575) + 0.45 * sqrt(1 - (c / w) ** 2) + 0.1 * t
                if z > best:
                    best, me, aa, tt = z, 1 + q, c / w, t
    return best, me, aa, tt
c    = cords()
r    = tile_random(c.id, seed=581).value
felt = fbm(freq=60, octaves=6, gain=0.8, seed=582)
lump = fbm(freq=22, octaves=4, gain=0.6, seed=583)
wool = ramp(0.4 * felt + 0.35 * lump + 0.25 * r, [(0.2, "#a89a80"), (0.5, "#d9d0bd"), (0.8, "#efe9dc")])
col  = mix(wool, "#a18c6b", dusty * c.t.smoothstep(0.3, 1) * 0.7) * (0.5 + 0.55 * c.height.smoothstep(0, 0.4))
material(relief=0.06, tile_size=0.4, base=surface(albedo=col, roughness=0.95, height=c.height + 0.09 * felt + 0.08 * lump))
