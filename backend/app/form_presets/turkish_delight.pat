# Rose and lemon jelly cubes in sugar, 20 cm across: soft cubes of set rosewater jelly tumbled in icing sugar, glowing cut faces under the powder
powder = 0.5       # icing sugar
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t")
def cubes(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(2):
                q = 476 + 20 * k
                dx, dy = x - i - 0.5 - 0.8 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                s0 = 0.4 + 0.05 * rnd(u, v, q + 5)
                e = -box(a, b, s0, s0 * (0.9 + 0.2 * rnd(u, v, q + 6)), 0.07)
                if e > 0:
                    t = e
                    h = 0.1 + 0.55 * z + 0.24 * sqrt(sqrt(clamp(e / 0.12, 0, 1))) + 0.35 * (rnd(u, v, q + 7) - 0.5) * a + 0.35 * (rnd(u, v, q + 8) - 0.5) * b
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = cubes()
hue  = ramp(tile_random(p.id, seed=484).value, [(0, "#d3506e"), (0.45, "#eba33a"), (0.7, "#e8c9a0"), (0.85, "#8fb35a")], interpolation="constant")
soft = fbm(freq=6, octaves=6, gain=0.62, seed=495)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=502)
crease = fbm(freq=14, octaves=5, gain=0.65, mode="ridged", seed=511)
pw   = (0.45 * soft + 0.35 * fine + 0.25 * crease - 0.68 + 0.42 * powder).smoothstep(0, 0.22)
material(relief=0.06, tile_size=0.2, base=surface(albedo=(mix(mix(hue * (0.75 + 0.4 * soft), "#f0ebe6", pw * 0.9), "#7a5a58", p.height.smoothstep(0.24, 0.05))) * (1 - 0.4 * vary * tile_random(p.id, seed=519).value),
    roughness=0.2 + 0.7 * pw, height=(p.height + 0.04 * pw + 0.02 * crease) * (0.4 + 1.2 * depth)))
