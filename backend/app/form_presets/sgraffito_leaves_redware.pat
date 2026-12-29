# Sgraffito pottery, 24 cm across: cream slip scratched away to red clay round running leaves, combed background, clear honey glaze
worn = 0.3         # slip rubbed off
gloss = 0.5        # how glossy it is
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id a b t s")
def leaves(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 4, j % 4
            for k in range(2):
                q = 827 + 20 * k
                dx, dy = x - i - 0.5 - 0.9 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                b2 = b + 0.18 * sin(a * 3 + 6 * rnd(u, v, q + 6))
                s = (a + 0.62) / 1.24
                if s > 0 and s < 1:
                    w = 0.34 * sin(3.1416 * s ** 0.75) ** 0.85 * (1 + 0.12 * abs(sin(s * 19)))
                    e = w - abs(b2)
                    if e > 0:
                        vv = s * 9 - abs(b2) * 9
                        t = max(smoothstep(abs(b2), 0.024, 0.012), smoothstep(abs(vv - round(vv)), 0.14, 0.07) * smoothstep(e, 0.03, 0.06))
                        t = max(t, smoothstep(e, 0.035, 0.02))
                        h = 0.3 + 0.6 * z
                        s = 1
                if h > best:
                    best, me, pa, pb = h, 1 + u + 4 * v + 16 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = leaves()
@pixel(units=1, out="comb")
def back(x, y):
    v = (y + 0.03 * sin(6.2832 * x * 2) + 0.012 * noise(x, y, 0.1, 0.1, 836)) * 44
    return smoothstep(abs(v - round(v)), 0.36, 0.2)
c    = back()
on   = p.height.smoothstep(0.05, 0.2)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=844)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=855)
gone = (0.5 * soft + 0.5 * fine - 0.68 + 0.3 * worn).smoothstep(0, 0.06)
cut  = max(mix(c.comb, p.t, on), gone)
edge = fbm(freq=60, octaves=3, gain=0.7, seed=862)
material(relief=0.006, tile_size=0.24, base=surface(albedo=(mix(mix("#dcc08a", "#ecdcb4", 0.5 * soft + 0.5 * edge), mix("#8a3f20", "#b05f34", 0.5 * soft + 0.5 * fine), cut)) * (1 - 0.4 * vary * tile_random(p.id, seed=871).value),
    roughness=((0.16 + 0.12 * soft + 0.1 * cut) * (1.5 - gloss)).clamp(0.02, 1), height=0.6 - 0.4 * cut + 0.08 * soft + 0.05 * edge))
