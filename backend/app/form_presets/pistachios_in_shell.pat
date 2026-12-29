# Pistachios in the shell, 11 cm across: cream shells sprung open, green kernels with purple skins in the gap, salted
salt = 0.4         # salt on the shells
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def nuts(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(2):
                q = 700 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                w = 0.4 * sqrt(max(1 - (a / 0.62) ** 2, 0)) + 0.0001
                if abs(b) < w:
                    s = b / w
                    dome = sqrt(1 - s * s) * sqrt(sqrt(max(1 - (a / 0.62) ** 2, 0)))
                    h = 0.08 + 0.48 * z + 0.4 * dome + 0.16 * (rnd(u, v, q + 5) - 0.5) * a
                    if rnd(u, v, q + 6) > 0.3:
                        op = 0.13 * smoothstep(a, -0.45, 0.4) + 0.0
                        g = abs(b - 0.05) - op
                        t = smoothstep(g, 0.0, -0.02)
                        h += 0.05 * smoothstep(abs(g - 0.015), 0.03, 0) - 0.12 * t
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = nuts()
r    = tile_random(p.id, seed=707).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=716)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=724)
line_ = aniso_noise(scale=(40, 40), octaves=3, gain=0.7, seed=735)
gr   = (white_noise(cells=420, seed=742) - 0.985 + 0.012 * salt).smoothstep(0, 0.004)
shell_ = ramp(0.4 * r + 0.3 * soft + 0.3 * line_, [(0.15, "#c9a878"), (0.5, "#e2cba0"), (0.9, "#f0e4c8")])
kern = mix(mix("#7f9440", "#b4bf62", fine), "#6d4152", (soft + 0.4 * r - 0.62).smoothstep(0, 0.1))
material(relief=0.055, tile_size=0.11, base=surface(albedo=(mix(mix(mix(shell_, "#f0eee8", gr * 0.8), kern, p.t), "#4c3520", p.height.smoothstep(0.2, 0.04))) * (1 - 0.4 * vary * tile_random(p.id, seed=751).value),
    roughness=0.5 + 0.15 * fine, height=(p.height + 0.012 * line_ + 0.02 * gr) * (0.4 + 1.2 * depth)))
