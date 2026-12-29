# Conchiglie, pasta shells, 16 cm across: ribbed shells heaped every way, some showing the curled slit, dry durum
ribs_ = 0.5        # depth of the ribs
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=7, out="height id a b t")
def shells(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 7, j % 7
            for k in range(2):
                q = 875 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                w = 0.46 * sqrt(max(1 - (a / 0.72) ** 2, 0)) + 0.001
                if abs(b) < w:
                    s = b / w
                    dome = sqrt(max(1 - s * s, 0)) * sqrt(sqrt(max(1 - (a / 0.72) ** 2, 0)))
                    t = 0.5 + 0.5 * cos(asin(s) * 15)
                    h = 0.08 + 0.45 * z + 0.42 * dome
                    if rnd(u, v, q + 6) > 0.45:
                        c = abs(s + 0.16 * sin(a * 4))
                        slit = smoothstep(c, 0.3 , 0.12)
                        roll = smoothstep(c, 0.62, 0.45) * smoothstep(c, 0.2, 0.4)
                        h = 0.08 + 0.45 * z + 0.36 * dome + 0.1 * roll - 0.36 * slit
                        t = mix(t, 0.3, max(slit, roll))
                if h > best:
                    best, me, pa, pb = h, 1 + u + 7 * v + 49 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = shells()
r    = tile_random(p.id, seed=882).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=891)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=899)
col  = mix("#c98f33", "#f3d180", 0.3 * r + 0.25 * soft + 0.2 * fine + 0.3 * p.t)
material(relief=0.07, tile_size=0.16, base=surface(albedo=(mix(col * (0.6 + 0.6 * p.height), "#54350f", p.height.smoothstep(0.2, 0.03))) * (1 - 0.4 * vary * tile_random(p.id, seed=910).value),
    roughness=0.52 + 0.2 * fine, height=(p.height + 0.06 * ribs_ * p.t + 0.006 * fine) * (0.4 + 1.2 * depth)))
