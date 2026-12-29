# Pomegranate, opened, 10 cm across: ruby seeds packed in chambers between pale yellow membranes, wet and glassy
ripe = 0.6         # depth of the red
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
w    = worley(scale=3, bend=0.35, seed=367)
wall = warp(w.border, amount=0.01, freq=8, seed=376).smoothstep(0.075, 0.03)
@pixel(units=9, out="height id a b t")
def arils(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 9, j % 9
            for k in range(2):
                q = 384 + 20 * k
                dx, dy = x - i - 0.5 - 0.8 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                d = hypot(a / 0.66, b / (0.5 - 0.12 * a))
                if d < 1:
                    t = smoothstep(hypot(a - 0.05, b), 0.3, 0.05)
                    h = 0.35 * z + 0.6 * sqrt(1 - d * d)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 9 * v + 81 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = arils()
r    = tile_random(p.id, seed=395).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=402)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=411)
gem  = ramp(0.3 * r + 0.55 * p.height + 0.4 * (0.6 - ripe), [(0.1, "#6b0d18"), (0.45, "#b01c2b"), (0.8, "#dd4650"), (1, "#f0948f")])
gem  = mix(gem, "#edb5a5", p.t * 0.35)
skin = mix("#dfc489", "#f0e3b8", 0.5 * soft + 0.5 * fine)
material(relief=0.035, tile_size=0.1, base=surface(albedo=(mix(mix(gem, "#4a0c12", p.height.smoothstep(0.3, 0.05)), skin, wall)) * (1 - 0.4 * vary * tile_random(p.id, seed=419).value),
    roughness=mix(0.07 + 0.08 * soft, 0.5, wall), height=(mix(0.8 * p.height, 0.75 + 0.15 * soft, wall)) * (0.4 + 1.2 * depth)))
