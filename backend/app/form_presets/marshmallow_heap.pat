# Marshmallows, 16 cm across: pink and white cylinders dusted with starch, squashed on each other, ends and sides showing
dust = 0.5         # starch dust
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t")
def mallows(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(2):
                q = 85 + 20 * k
                dx, dy = x - i - 0.5 - 0.9 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                if rnd(u, v, q + 5) > 0.4:
                    e = 0.5 - hypot(a, b * 1.06)
                    if e > 0:
                        t = 1
                        h = 0.1 + 0.5 * z + 0.4 * sqrt(sqrt(clamp(e / 0.3, 0, 1))) + 0.14 * (rnd(u, v, q + 6) - 0.5) * a
                else:
                    e = -box(a, b, 0.55, 0.48, 0.12)
                    if e > 0:
                        h = 0.06 + 0.5 * z + 0.42 * sqrt(max(1 - (b / 0.49) ** 2, 0)) * smoothstep(e, -0.05, 0.1)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = mallows()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=92)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=101)
hue  = mix("#efe9e2", "#eeb3bd", (tile_random(p.id, seed=109).value - 0.5).smoothstep(0, 0.02))
pore = scatter(count=1800, size=0.003, scale=(0.2, 1), softness=1, seed=120)
pw   = (0.5 * soft + 0.5 * fine - 0.6 + 0.3 * dust).smoothstep(0, 0.2)
material(relief=0.065, tile_size=0.16, base=surface(albedo=(mix(mix(hue, "#efe9e4", pw * 0.6), "#a58279", p.height.smoothstep(0.3, 0.02))) * (1 - 0.4 * vary * tile_random(p.id, seed=127).value),
    roughness=0.62 + 0.25 * pw, height=(p.height - 0.012 * pore.height + 0.01 * fine) * (0.4 + 1.2 * depth)))
