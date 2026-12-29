# Hundreds and thousands, 3 cm across: tiny sugar balls in bright mixed colours packed tight, chalky shells, nonpareils
chalk = 0.4        # chalky dust
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=11, out="height id a b t")
def beads(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 11, j % 11
            for k in range(2):
                q = 83 + 20 * k
                dx, dy = x - i - 0.5 - 0.8 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                d = hypot(a, b) / (0.56 + 0.1 * rnd(u, v, q + 5))
                if d < 1:
                    h = 0.3 * z + 0.62 * sqrt(1 - d * d)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 11 * v + 121 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = beads()
hue  = ramp(tile_random(p.id, seed=93).value, [(0, "#f0eee8"), (0.2, "#d93a3f"), (0.36, "#f2c53a"), (0.53, "#4f9ed1"), (0.68, "#66ad54"), (0.82, "#ea8a3c"), (0.92, "#d978a6")], interpolation="constant")
pitted = fbm(freq=60, octaves=4, gain=0.8, seed=103)
material(relief=0.055, tile_size=0.03, base=surface(albedo=(mix(hue * (0.82 + 0.25 * pitted), "#efe9e2", (pitted - 0.62 + 0.2 * chalk).smoothstep(0, 0.25) * 0.4) * p.height.smoothstep(-0.05, 0.4)) * (1 - 0.4 * vary * tile_random(p.id, seed=113).value),
    roughness=0.42 + 0.25 * pitted, height=(p.height + 0.012 * pitted) * (0.4 + 1.2 * depth)))
