# Fusilli, corkscrew pasta, 16 cm across: tight golden spirals heaped every way, deep turns, matt dry dough
twist = 0.6        # depth of the turns
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def screws(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(3):
                q = 490 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                p1 = a * 13 + 6 * rnd(u, v, q + 5)
                w = 0.2 + 0.05 * sin(p1 + sign(b) * 1.2)
                if abs(b) < w and abs(a) < 0.85 + 0.1 * rnd(u, v, q + 6):
                    s = b / w
                    t = 0.5 + 0.5 * sin(p1 + s * 1.7)
                    h = 0.08 + 0.46 * z + 0.3 * sqrt(1 - s * s) + 0.16 * (rnd(u, v, q + 7) - 0.5) * a + 0.24 * (t - 0.6)
                    
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = screws()
r    = tile_random(p.id, seed=497).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=506)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=514)
col  = mix("#bd7f26", "#f3cf7c", 0.25 * r + 0.25 * soft + 0.15 * fine + 0.5 * p.t.pow(1.4))
material(relief=0.06, tile_size=0.16, base=surface(albedo=(mix(col * (0.72 + 0.4 * p.height), "#5a3910", p.height.smoothstep(0.16, 0.02))) * (1 - 0.4 * vary * tile_random(p.id, seed=525).value),
    roughness=0.55 + 0.2 * fine, height=(p.height + 0.1 * (twist - 0.6) * p.t + 0.008 * fine) * (0.4 + 1.2 * depth)))
