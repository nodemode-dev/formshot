# Rock sugar, 10 cm across: big clear amber crystals grown over each other, flat bevelled faces, honey-gold depths
amber = 0.5        # how golden
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=5, out="height id a b t")
def gems(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot = 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 5, j % 5
            for k in range(2):
                q = 460 + 20 * k
                dx, dy = x - i - rnd(u, v, q + 1), y - j - rnd(u, v, q + 2)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t = 0
                s0 = 0.42 + 0.3 * rnd(u, v, q + 5)
                px = max(abs(a) * 1.0, abs(a) * 0.5 + abs(b) * 0.95)
                e = s0 - max(px, abs(b) * 1.15)
                if e > 0:
                    bv = clamp(e / (0.12 + 0.12 * rnd(u, v, q + 6)), 0, 1)
                    t = bv
                    h = 0.08 + 0.5 * z + 0.3 * bv + 0.5 * (rnd(u, v, q + 7) - 0.5) * a + 0.5 * (rnd(u, v, q + 8) - 0.5) * b
                if h > best:
                    best, me, pa, pb = h, 1 + u + 5 * v + 25 * k, a, b
                    ot = t
    return best, me, pa, pb, ot
p    = gems()
r    = tile_random(p.id, seed=467).value
fine = fbm(freq=90, octaves=4, gain=0.85, seed=476)
vein = warp(fbm(freq=9, octaves=5, gain=0.6, mode="ridged", seed=484), amount=0.03, seed=495)
face = p.t.smoothstep(0.9, 1)
lit  = 0.35 * p.height + 0.3 * r + 0.3 * vein + 0.15 * face
material(relief=0.045, tile_size=0.1, base=surface(albedo=(ramp(lit + 0.35 * (0.5 - amber), [(0.15, "#8a4a12"), (0.4, "#c98327"), (0.65, "#e8b45a"), (0.95, "#f3dfae")])) * (1 - 0.4 * vary * tile_random(p.id, seed=502).value),
    roughness=0.06 + 0.12 * vein + 0.06 * fine, height=(p.height + 0.015 * vein) * (0.4 + 1.2 * depth)))
