# Shredded paper, 22 cm across: long cut strips of white, printed and coloured office paper curling over each other
printed = 0.5      # share of printed strips
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t s")
def strips(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(3):
                q = 258 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                b2 = b + 0.55 * (rnd(u, v, q + 5) - 0.5) * a * a + 0.08 * sin(a * 3 + 6 * rnd(u, v, q + 6))
                w = 0.085
                if abs(b2) < w and abs(a) < 1.7:
                    tw = sin(a * (0.6 + 1.6 * rnd(u, v, q + 7)) + 6 * rnd(u, v, q + 8))
                    t = b2 / w * 0.5 + 0.5
                    s = a
                    h = 0.06 + 0.7 * z + 0.1 * tw + 0.08 * (b2 / w) * cos(a * 1.3 + 6 * rnd(u, v, q + 9)) + 0.08 * (rnd(u, v, q + 10) - 0.5) * a
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = strips()
r    = tile_random(p.id, seed=268).value
k    = tile_random(p.id, seed=278).value
@pixel(units=5, out="ink")
def print_(x, y):
    n = 2 + floor(3 * k)
    f = p.t * n
    c = floor(p.s * 13)
    return smoothstep(abs(f - floor(f) - 0.5), 0.28, 0.2) * (rnd(c + 60, floor(f) + 9 * p.id, 3) > 0.35) * smoothstep(abs(fract(p.s * 13) - 0.5), 0.45, 0.35)
q    = print_()
fine = fbm(freq=110, octaves=4, gain=0.9, seed=288)
hue  = ramp(r, [(0, "#e9e6df"), (0.72, "#f0e39a"), (0.8, "#e8b3bd"), (0.88, "#a9cfe0"), (0.95, "#b5d6a4")], interpolation="constant")
ink  = q.ink * (k - 1 + printed).smoothstep(0, 0.01) * (0.72 - r).smoothstep(0, 0.01)
material(relief=0.055, tile_size=0.22, base=surface(albedo=(mix(mix(hue * (0.88 + 0.12 * fine), "#4b4d55", ink * 0.75), "#4d4a45", p.height.smoothstep(0.12, 0.0))) * (1 - 0.4 * vary * tile_random(p.id, seed=298).value),
    roughness=0.85, height=(p.height + 0.004 * fine) * (0.4 + 1.2 * depth)))
