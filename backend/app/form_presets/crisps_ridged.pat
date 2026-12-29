# Ridged potato crisps, 22 cm across: wavy cut golden crisps curled and piled, deep ridges, browned edges, salt
salt = 0.5         # salt on the crisps
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t s")
def crisps(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(1):
                q = 194 + 20 * k
                dx, dy = x - i - 0.5 - 0.9 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                an2 = atan2(b, a)
                sz = 0.8 + 0.12 * rnd(u, v, q + 5) + 0.05 * sin(an2 * 2 + 6 * rnd(u, v, q + 6)) + 0.02 * sin(an2 * 5)
                d = hypot(a, b * 1.2) / sz
                if d < 1:
                    t = 0.5 + 0.5 * cos(b * 42)
                    s = d
                    cv = (rnd(u, v, q + 7) - 0.5)
                    h = 0.12 + 0.55 * z + 0.35 * cv * (a * a - b * b) + 0.28 * (rnd(u, v, q + 8) - 0.5) * a + 0.2 * (rnd(u, v, q + 9) - 0.5) * b + 0.07 * t
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = crisps()
r    = tile_random(p.id, seed=205).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=212)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=221)
blis = scatter(count=420, size=0.008, scale=(0.2, 1), softness=1, seed=229)
gr   = (white_noise(cells=360, seed=240) - 0.988 + 0.014 * salt).smoothstep(0, 0.003)
col  = ramp(0.3 * r + 0.3 * soft + 0.25 * p.t + 0.5 * p.s.smoothstep(0.75, 1) * 0.6, [(0.1, "#f2d98f"), (0.4, "#ecc35c"), (0.7, "#d59a34"), (1, "#a3641c")])
material(relief=0.06, tile_size=0.22, base=surface(albedo=(mix(mix(col, "#f0eee8", gr * 0.8), "#6b4314", p.height.smoothstep(0.14, 0.0))) * (1 - 0.4 * vary * tile_random(p.id, seed=247).value),
    roughness=0.4 + 0.15 * fine, height=(p.height + 0.03 * blis.height + 0.01 * gr) * (0.4 + 1.2 * depth)))
