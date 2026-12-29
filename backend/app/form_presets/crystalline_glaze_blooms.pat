# Crystalline glaze, 20 cm across: zinc crystals grown as silky fans and full rounds in a pale blue glaze, rings from the cooling, gold ground
grown = 0.6        # size of the crystals
gloss = 0.5        # how glossy it is
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id a b t s")
def blooms(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 4, j % 4
            for k in range(1):
                q = 431 + 20 * k
                dx, dy = x - i - 0.5 - 0.95 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.95 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                an2 = atan2(b, a)
                sz = (0.3 + 0.55 * rnd(u, v, q + 5)) * (0.55 + 0.75 * grown)
                ed = 1 + 0.07 * sin(an2 * 7 + 6 * rnd(u, v, q + 6)) + 0.03 * sin(an2 * 23)
                d = hypot(a, b) / (sz * ed)
                if d < 1 and rnd(u, v, q + 7) < 0.8:
                    ray = 0.5 + 0.28 * sin(an2 * 46 + 4 * sin(d * 7 + 6 * rnd(u, v, q + 8))) + 0.22 * sin(an2 * 101 + 9 * rnd(u, v, q + 9))
                    fan = 0.5 + 0.5 * cos(an2 * 2 + 6 * rnd(u, v, q + 10))
                    t = ray
                    s = d
                    h = 0.2 + 0.4 * z + 0.4 * (1 - d) * 0.6 + 0.12 * fan
                if h > best:
                    best, me, pa, pb = h, 1 + u + 4 * v + 16 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = blooms()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=439)
on   = p.height.smoothstep(0.02, 0.15)
ring_ = (p.s - 0.7).smoothstep(0, 0.02) * (0.78 - p.s).smoothstep(0, 0.02)
flow = warp(fbm(freq=5, octaves=4, gain=0.55, seed=450), amount=0.1, seed=457)
ground_ = ramp(0.6 * flow + 0.4 * soft, [(0.2, "#b98f55"), (0.5, "#d9bd86"), (0.85, "#ead9b2")])
cry  = ramp(0.6 * p.t + 0.35 * p.s + 0.1 * soft, [(0.1, "#3f6f9f"), (0.45, "#7fa9c8"), (0.75, "#b9d2df"), (1, "#e3ecec")])
material(relief=0.002, tile_size=0.2, base=surface(albedo=(mix(ground_, mix(cry, "#2f5a8c", ring_ * 0.6), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=466).value),
    roughness=((0.07 + 0.16 * on * p.t) * (1.5 - gloss)).clamp(0.02, 1), height=0.4 + 0.2 * flow + 0.25 * on * (0.6 + 0.4 * p.t) + 0.1 * p.height))
