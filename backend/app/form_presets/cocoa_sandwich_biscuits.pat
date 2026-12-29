# Cocoa sandwich biscuits, 18 cm across: dark round biscuits with an embossed ring of dashes, vanilla cream showing at the rim, piled up
emboss = 0.5       # depth of the stamped pattern
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id a b t s")
def rounds(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 4, j % 4
            for k in range(1):
                q = 829 + 20 * k
                dx, dy = x - i - 0.5 - 0.55 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.55 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                d = hypot(a, b)
                if d < 0.66:
                    an2 = atan2(b, a)
                    rim = 0.5 + 0.5 * cos(an2 * 60)
                    pat = 0
                    if d > 0.5:
                        pat = rim * 0.8
                    if abs(d - 0.42) < 0.035:
                        pat = smoothstep(abs(sin(an2 * 12)), 0.35, 0.6)
                    if d < 0.3:
                        pet = 0.17 + 0.11 * abs(cos(an2 * 4))
                        pat = smoothstep(abs(d - pet), 0.028, 0.012)
                    s = pat
                    t = 1
                    tl = 0.12 * ((rnd(u, v, q + 5) - 0.5) * a + (rnd(u, v, q + 6) - 0.5) * b)
                    h = 0.1 + 0.75 * z + tl + 0.05 * pat
                    if d > 0.62:
                        h -= 0.05
                        t = 0.0 if rnd(u, v, q + 7) > 0.0 else 1
                if h > best:
                    best, me, pa, pb = h, 1 + u + 4 * v + 16 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = rounds()
r    = tile_random(p.id, seed=840).value
fine = fbm(freq=90, octaves=4, gain=0.85, seed=847)
crumb = fbm(freq=50, octaves=5, gain=0.82, seed=856)
on   = p.height.smoothstep(0.02, 0.09)
dark = mix("#2a1c16", "#4d352a", 0.5 * crumb + 0.25 * r + 0.3 * p.s)
material(relief=0.03, tile_size=0.18, base=surface(albedo=(mix("#1f1814", mix("#efe6d4", dark, p.t), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=864).value),
    roughness=mix(0.4, 0.68 + 0.12 * fine, p.t), height=(p.height + 0.05 * (emboss - 0.3) * p.s + 0.014 * crumb) * (0.4 + 1.2 * depth)))
