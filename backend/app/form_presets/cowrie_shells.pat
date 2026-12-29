# Cowrie shells, 10 cm across: glossy cream shells heaped mouth up, each with a toothed slit, a few humped backs with a gold ring
gold = 0.6         # colour of the backs
@pixel(units=6, out="height id slit back e")
def heap(x, y):
    best, me, sl, bk, ee = 0, 0, 0, 0, 0
    for p in range(2):
        for g in range(9):
            i, j = floor(x) + g % 3 - 1, floor(y) + floor(g / 3) - 1
            u, v = i % 6, j % 6
            dx, dy = x - i - 0.5 * p - 0.25 - 0.35 * (rnd(u, v, 2331 + 9 * p) - 0.5), y - j - 0.5 * p - 0.25 - 0.35 * (rnd(u, v, 2332 + 9 * p) - 0.5)
            th = 6.2832 * rnd(u, v, 2333 + 9 * p)
            l, a = dx * cos(th) + dy * sin(th), dy * cos(th) - dx * sin(th)
            w = 0.41 * (1 + 0.16 * l / 0.6)
            d = (abs(l) / 0.6) ** 2.2 + (a / w) ** 2
            if d < 1:
                z = 0.4 * sqrt(1 - d) + 0.42 * rnd(u, v, 2334 + 9 * p) + 0.08
                if z > best:
                    b = rnd(u, v, 2335 + 9 * p) > 0.68
                    c = a + 0.35 * l * l - 0.03
                    tooth = 0.5 + 0.5 * cos(l * 62)
                    s = smoothstep(abs(c), 0.05 + 0.075 * (1 - tooth), 0.03 + 0.05 * (1 - tooth)) * smoothstep(abs(l), 0.56, 0.48)
                    best, me, sl, bk, ee = z - 0.13 * s * (1 - b), 1 + u + 6 * v + 36 * p, s * (1 - b), b, d
    return best, me, sl, bk, ee
c    = heap()
r    = tile_random(c.id, seed=2341).value
fine = fbm(freq=70, octaves=4, gain=0.75, seed=2342)
belly = mix("#dccdb0", "#f0ead8", 0.6 * r + 0.4 * fine)
hump = mix("#b8b0a0", "#d6cdbc", fine)
hump = mix(hump, "#e0a02f", (0.06 - abs(c.e - 0.5)).smoothstep(0, 0.03) * gold)
hump = mix(hump, belly, c.e.smoothstep(0.62, 0.72))
col  = mix(mix(belly, "#5a3f2c", c.slit * 0.85), hump, c.back)
on   = c.height.smoothstep(0.02, 0.15)
material(relief=0.13, tile_size=0.1, base=surface(albedo=mix("#4a3a2c", col, on), roughness=0.1 + 0.08 * fine, height=c.height))
