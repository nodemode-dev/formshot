# Penne, ridged pasta quills, 16 cm across: slant-cut ribbed tubes heaped every way, dark hollow ends, dry yellow durum
ridge = 0.5        # depth of the ribs
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def quills(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(3):
                q = 160 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                w = 0.21
                a2 = a - 0.62 * b
                if abs(b) < w and abs(a2) < 0.8:
                    s = b / w
                    t = 0.5 + 0.5 * cos(asin(s) * 13)
                    h = 0.1 + 0.5 * z + 0.34 * sqrt(1 - s * s) + 0.16 * (rnd(u, v, q + 6) - 0.5) * a
                    en = 0.8 - a2
                    c = hypot((a2 - 0.8) / 0.17, s)
                    if en < 0.17 * sqrt(1 - s * s) and rnd(u, v, q + 7) > 0.25:
                        h = 0.1 + 0.5 * z + 0.3 - 0.5 * smoothstep(c, 1, 0.72)
                        t = -1
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = quills()
r    = tile_random(p.id, seed=167).value
rib  = p.t.clamp()
mouth = (-1 * p.t).clamp()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=176)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=184)
col  = mix("#cc922f", "#efc66a", 0.3 * r + 0.3 * soft + 0.2 * fine + 0.3 * rib)
material(relief=0.055, tile_size=0.16, base=surface(albedo=(mix(col * (0.7 + 0.5 * p.height), "#5d3b12", max(p.height.smoothstep(0.2, 0.05), mouth * 0.35))) * (1 - 0.4 * vary * tile_random(p.id, seed=195).value),
    roughness=0.5 + 0.2 * fine, height=(p.height + 0.045 * ridge * rib + 0.006 * fine) * (0.4 + 1.2 * depth)))
