# Salmon roe, 5 cm across: glassy orange pearls lying on each other, a darker red eye of oil in each, wet and shining
eye_ = 0.5         # strength of the red spot
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=7, out="height id a b t s")
def pearls(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 7, j % 7
            for k in range(2):
                q = 395 + 20 * k
                dx, dy = x - i - 0.5 - 0.7 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.7 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                d = hypot(a, b) / (0.6 + 0.06 * rnd(u, v, q + 5))
                if d < 1:
                    c = hypot(a - 0.24 * (rnd(u, v, q + 6) - 0.5), b - 0.24 * (rnd(u, v, q + 7) - 0.5) - 0.1)
                    t = smoothstep(c, 0.24, 0.1)
                    s = smoothstep(d, 0.72, 1.0)
                    h = 0.35 * z + 0.6 * sqrt(1 - d * d)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 7 * v + 49 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = pearls()
r    = tile_random(p.id, seed=402).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=411)
glow = ramp(0.35 * r + 0.4 * p.height + 0.35 * p.s, [(0.1, "#c23c12"), (0.45, "#e8641f"), (0.8, "#f59a48"), (1, "#f8bd78")])
material(relief=0.055, tile_size=0.05, base=surface(albedo=(mix(mix(glow, "#a8200f", p.t * (0.35 + 0.8 * eye_)), "#7a1f0c", p.height.smoothstep(0.35, 0.05))) * (1 - 0.4 * vary * tile_random(p.id, seed=419).value),
    roughness=0.04 + 0.05 * soft, height=(p.height + 0.004 * soft) * (0.4 + 1.2 * depth)))
