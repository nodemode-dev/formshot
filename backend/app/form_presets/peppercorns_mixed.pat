# Mixed peppercorns, 4.5 cm across: black, white, green and pink pepper, shrivelled netted skins, round grains packed
shrivel = 0.5      # how wrinkled the skins are
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=8, out="height id a b t")
def corns(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 8, j % 8
            for k in range(2):
                q = 336 + 20 * k
                dx, dy = x - i - 0.5 - 0.9 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                d = hypot(a, b) / (0.5 + 0.12 * rnd(u, v, q + 5))
                if d < 1:
                    t = rnd(u, v, q + 6)
                    h = 0.3 * z + 0.62 * sqrt(1 - d * d)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 8 * v + 64 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = corns()
kind = ramp(p.t, [(0, "#3a2d27"), (0.42, "#d9c8a4"), (0.62, "#6e7544"), (0.8, "#b5505a")], interpolation="constant")
net  = worley(scale=64, bend=0.8, seed=344)
rib  = (1 - net.border.smoothstep(0, 0.22))
smo  = (p.t - 0.42).smoothstep(0, 0.01) * (0.62 - p.t).smoothstep(0, 0.01)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=355)
material(relief=0.05, tile_size=0.045, base=surface(albedo=(kind * (0.62 + 0.45 * rib * (1 - smo) + 0.3 * smo + 0.25 * fine) * p.height.smoothstep(-0.1, 0.4)) * (1 - 0.4 * vary * tile_random(p.id, seed=362).value),
    roughness=0.62 + 0.15 * fine, height=(p.height + (0.12 * shrivel * rib * (1 - 0.8 * smo) + 0.02 * fine) * p.height.smoothstep(0, 0.2)) * (0.4 + 1.2 * depth)))
