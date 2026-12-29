# Glass marbles, 10 cm across: cat eyes, swirls and clear balls lying close, twisted ribbons of colour inside, tiny chips
chips = 0.3        # small chips and scratches
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t s")
def alleys(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(1):
                q = 158 + 20 * k
                dx, dy = x - i - 0.5 - 0.35 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.35 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                d = hypot(a, b) / 0.56
                if d < 1:
                    nz = sqrt(1 - d * d)
                    lx, ly = a / (0.56 + 0.3 * nz), b / (0.56 + 0.3 * nz)
                    k = rnd(u, v, q + 5)
                    if k < 0.45:
                        w = 0.34 * sqrt(max(1 - (lx / 0.62) ** 2, 0))
                        c = ly - 0.12 * sin(lx * 7 + 6 * rnd(u, v, q + 6))
                        t = smoothstep(abs(c), w * 0.55, w * 0.4) * (abs(lx) < 0.6)
                        s = 0
                    elif k < 0.8:
                        t = smoothstep(sin(ly * 15 + 3 * sin(lx * 5 + 6 * rnd(u, v, q + 6)) + 6 * rnd(u, v, q + 7)), 0.0, 0.25)
                        s = 1
                    else:
                        t, s = 0, 2
                    h = 0.12 + 0.2 * z + 0.62 * nz
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = alleys()
set_ = [(0, "#d63a34"), (0.17, "#2f6fc0"), (0.34, "#f0c02f"), (0.5, "#3f9f5a"), (0.66, "#efece2"), (0.83, "#e27a2c")]
ca   = ramp(tile_random(p.id, seed=168).value, set_, interpolation="constant")
cb   = ramp(tile_random(p.id, seed=178).value, set_, interpolation="constant")
clear_ = mix("#9fb8ae", "#dcebe4", p.height)
scr  = scratches(count=int(500 * chips), length=(0.004, 0.025), width=0.0014, angle_spread=180, curve=0.5, seed=188)
swi  = p.s.smoothstep(0.4, 0.6) * p.s.smoothstep(1.6, 1.4)
cle  = p.s.smoothstep(1.4, 1.6)
col  = mix(mix(mix(clear_, ca, p.t), mix(cb, ca, p.t), swi), mix(ca, clear_, 0.45), cle)
material(relief=0.09, tile_size=0.1, base=surface(albedo=(mix(mix(col * (0.8 + 0.3 * p.height), "#f0f0ec", scr * 0.5), "#2b2a28", p.height.smoothstep(0.32, 0.05))) * (1 - 0.4 * vary * tile_random(p.id, seed=198).value),
    roughness=0.03 + 0.3 * scr, height=(p.height - 0.006 * scr) * (0.4 + 1.2 * depth)))
