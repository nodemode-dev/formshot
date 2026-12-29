# Borlotti beans, 9 cm across: cream beans marbled with wine-red streaks, smooth polished skins, pale navel scars
marbling = 0.5     # share of red marbling
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=6, out="height id a b t")
def beans(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 6, j % 6
            for k in range(2):
                q = 746 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                b2 = b + 0.22 * a * a - 0.06
                e = 1 - (abs(a) / 0.66) ** 2.3 - (b2 / 0.37) ** 2
                if e > 0:
                    t = smoothstep(hypot(a / 0.12, (b2 - 0.27) / 0.05), 1.1, 0.8) * (rnd(u, v, q + 5) > 0.4)
                    h = 0.08 + 0.45 * z + 0.42 * sqrt(e) + 0.12 * (rnd(u, v, q + 6) - 0.5) * a
                if h > best:
                    best, me, pa, pb = h, 1 + u + 6 * v + 36 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = beans()
r    = tile_random(p.id, seed=754).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=765)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=772)
@pixel(units=6, out="mark")
def streaks(x, y):
    k = p.id * 1.7
    return sin(p.a * 9 + k + 2.2 * sin(p.b * 11 + k * 2)) + 0.8 * sin(p.b * 17 - k + 2 * sin(p.a * 7 + k * 3)) + 0.7 * sin(p.a * 31 + p.b * 23 + 2 * sin(p.b * 29 + k))
st   = streaks()
red  = (0.3 * st + 0.3 * fine + 0.25 * soft - 0.6 + 0.4 * marbling).smoothstep(0, 0.12)
material(relief=0.055, tile_size=0.09, base=surface(albedo=(mix(mix(mix(mix("#dbb892", "#ecd8b8", r), mix("#6f1f2c", "#9a3a42", r), red), "#f0e6d2", p.t), "#4a2b27", p.height.smoothstep(0.24, 0.04))) * (1 - 0.4 * vary * tile_random(p.id, seed=781).value),
    roughness=0.2 + 0.12 * soft, height=(p.height - 0.03 * p.t + 0.004 * fine) * (0.4 + 1.2 * depth)))
