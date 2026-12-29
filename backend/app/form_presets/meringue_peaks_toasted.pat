# Toasted meringue, 18 cm across: swirled white peaks drawn up with a spoon, tips burnt brown with a torch, soft satin foam
burnt = 0.5        # how far the tips are toasted
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t")
def peaks(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 5, j % 5
            for k in range(1):
                q = 785 + 20 * k
                dx, dy = x - i - 0.5 - 0.8 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                d = hypot(a, b)
                if d < 1:
                    an2 = atan2(b, a)
                    sw = 0.5 + 0.5 * sin(an2 * 2 + d * 9 * (1 if rnd(u, v, q + 5) > 0.5 else -1) + 6 * rnd(u, v, q + 6))
                    c = 1 - d
                    h = 0.18 + 0.12 * z + c * c * (0.55 + 0.4 * z) + 0.16 * sw * c * (1 - c) * 2.2 + 0.1 * c
                    h = h * smoothstep(c, 0, 0.3)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = peaks()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=792)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=801)
h2   = warp(p.height, amount=0.02, freq=6, octaves=3, seed=809)
heat = (h2 + 0.3 * soft - 0.75 + 0.35 * burnt).smoothstep(0, 0.35)
foam = scatter(count=1500, size=0.0028, scale=(0.2, 1), softness=1, seed=820)
material(relief=0.075, tile_size=0.18, base=surface(albedo=(mix(mix("#e2d8c6", "#f0ece3", h2.smoothstep(0, 0.5)), ramp(heat, [(0, "#efd9ad"), (0.35, "#d39a4d"), (0.7, "#8d4d1e"), (1, "#4a2613")]), heat.smoothstep(0.02, 0.35))) * (1 - 0.4 * vary * tile_random(p.id, seed=827).value),
    roughness=0.42 + 0.15 * fine, height=(h2 - 0.012 * foam.height + 0.01 * fine) * (0.4 + 1.2 * depth)))
