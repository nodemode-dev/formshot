# Sour gummy rings, 16 cm across: chewy rings, half peach half red, thick with sour sugar crystals, heaped up
sugar = 0.6        # sugar crystals
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def hoops(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(1):
                q = 739 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                d = abs(hypot(a, b) - 0.5)
                if d < 0.23:
                    h = 0.12 + 0.55 * z + 0.3 * sqrt(1 - (d / 0.23) ** 2) + 0.16 * (rnd(u, v, q + 5) - 0.5) * a + 0.16 * (rnd(u, v, q + 6) - 0.5) * b
                    t = smoothstep(b + 0.05 * sin(a * 9), -0.1, 0.1)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = hoops()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=750)
cr   = worley(scale=130, bend=0.4, seed=757)
gr   = (tile_random(cr.id, seed=766).value - 1 + 0.9 * sugar).smoothstep(0, 0.1) * cr.border.smoothstep(0, 0.2)
lead = mix(mix("#d23a2f", "#e4553d", soft), mix("#ee9a45", "#f7bd66", soft), p.t)
material(relief=0.055, tile_size=0.16, base=surface(albedo=(mix(mix(lead * (0.75 + 0.4 * p.height), "#f0ebe4", gr * 0.62), "#5a1c12", p.height.smoothstep(0.18, 0.02))) * (1 - 0.4 * vary * tile_random(p.id, seed=774).value),
    roughness=0.25 + 0.4 * gr, height=(p.height + 0.045 * gr * p.height.smoothstep(0.05, 0.2)) * (0.4 + 1.2 * depth)))
