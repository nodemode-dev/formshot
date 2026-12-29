# Clear resin with pressed flowers, 16 cm across: daisies, blue petals and fern bits floating at different depths in glossy cast resin, small bubbles
bubbles = 0.4      # air bubbles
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
                q = 586 + 20 * k
                dx, dy = x - i - 0.5 - 0.95 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.95 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                an2 = atan2(b, a)
                kind = rnd(u, v, q + 5)
                d = hypot(a, b)
                np = 12 if kind < 0.4 else 5
                sz = (0.62 if kind < 0.4 else 0.46) * (0.7 + 0.4 * rnd(u, v, q + 6))
                pt = abs(cos(an2 * np * 0.5)) ** (0.55 if kind < 0.4 else 0.3)
                if d < sz * (0.3 + 0.7 * pt) * (0.95 + 0.05 * sin(an2 * 3)):
                    t = 1 + (kind > 0.4) + (kind > 0.7)
                    s = d / sz
                    h = 0.2 + 0.7 * z
                    if d < 0.14 * (1 if kind < 0.4 else 0.5):
                        t = 4
                if h > best:
                    best, me, pa, pb = h, 1 + u + 4 * v + 16 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = blooms()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=594)
fern = scatter(count=70, shape="leaf", size=0.03, scale=(0.4, 1), aspect=0.3, value=(0.5, 1), seed=605)
vein = fbm(freq=70, octaves=3, gain=0.7, mode="ridged", seed=612)
bub  = scatter(count=int(420 * bubbles + 4), size=0.0052, scale=(0.15, 1), softness=1, seed=621)
col  = mix(mix(mix("#ece9e0", "#5c74b8", (p.t - 1.5).smoothstep(0, 0.01)), "#cf6f8e", (p.t - 2.5).smoothstep(0, 0.01)), "#d9a52e", (p.t - 3.5).smoothstep(0, 0.01))
col  = col * (0.72 + 0.35 * vein) * (0.75 + 0.35 * p.s)
deep = mix("#86aaa2", "#adc9bd", soft)
on   = p.t.clamp()
lf   = fern.height.smoothstep(0.1, 0.3)
bas  = mix(deep, mix("#5f7440", "#8ca05c", vein), lf * 0.8)
material(relief=0.004, tile_size=0.16, base=surface(albedo=(mix(mix(bas, mix(deep, col, 0.45 + 0.6 * p.height), on), "#f0f0ea", bub.height * 0.6)) * (1 - 0.4 * vary * tile_random(p.id, seed=629).value),
    roughness=((0.04 + 0.05 * soft) * (1.5 - gloss)).clamp(0.02, 1), height=0.5 + 0.12 * soft + 0.1 * bub.height))
