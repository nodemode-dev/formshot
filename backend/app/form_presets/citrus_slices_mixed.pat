# Orange, lemon and lime slices, 30 cm across: thin wheels of citrus overlapping, glowing segments of juice sacs, white pith, dimpled peel
juicy = 0.6        # wetness
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=4, out="height id a b t s")
def wheels(x, y):
    best, me, pa, pb = 0, 0, 0, 0
    ot, os = 0, 0
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 4, j % 4
            for k in range(1):
                q = 224 + 20 * k
                dx, dy = x - i - 0.5 - 0.5 * (rnd(u, v, q + 1) - 0.5), y - j - 0.5 - 0.5 * (rnd(u, v, q + 2) - 0.5)
                an = 6.2832 * rnd(u, v, q + 3)
                a, b = dx * cos(an) + dy * sin(an), dy * cos(an) - dx * sin(an)
                z, h = rnd(u, v, q + 4), 0
                t, s = 0, 0
                sz = 0.66 + 0.08 * rnd(u, v, q + 5)
                d = hypot(a, b) / sz
                if d < 1:
                    t = d
                    s = atan2(b, a)
                    h = 0.12 + 0.74 * z + 0.05 * smoothstep(d, 1, 0.96)
                if h > best:
                    best, me, pa, pb = h, 1 + u + 4 * v + 16 * k, a, b
                    ot, os = t, s
    return best, me, pa, pb, ot, os
p    = wheels()
@pixel(units=4, out="wall sac")
def inside(x, y):
    n = 10
    w = p.s / 6.2832 * n + 0.12 * sin(p.s * 3 + p.id) + 0.5
    k = floor(w)
    f = (w - k - 0.5) * 6.2832 * p.t / n
    half = 3.1416 * p.t / n
    side = half - abs(f)
    e = min(side - 0.018, min(0.83 - p.t, p.t - 0.09 + 0.02 * side))
    e = e + 0.03 * smoothstep(side, 0.08, 0) * 0 - 0.05 * smoothstep(half - side, half * 0.6, half) * (p.t > 0.7)
    r2 = p.t * 9 + 2.6 * noise(x, y, 0.09, 0.09, 235)
    sac = 0.5 + 0.5 * sin(p.s * 74 + 4 * noise(x, y, 0.12, 0.12, 242))
    sac = sac * (0.6 + 0.4 * sin(r2))
    return smoothstep(e, -0.008, 0.02), sac
q    = inside()
fine = fbm(freq=90, octaves=4, gain=0.85, seed=251)
k    = tile_random(p.id, seed=259).value
flesh = mix(mix(mix("#ec7f16", "#fbb648", q.sac), mix("#e8c22a", "#f7e684", q.sac), (k - 0.42).smoothstep(0, 0.01)), mix("#8fb03a", "#d0de86", q.sac), (k - 0.72).smoothstep(0, 0.01))
peel = mix(mix("#e2761a", "#ecc02c", (k - 0.42).smoothstep(0, 0.01)), "#5f8a2c", (k - 0.72).smoothstep(0, 0.01))
pith = mix("#efe3c2", "#f0ebdc", fine)
rim  = p.t.smoothstep(0.93, 0.955)
material(relief=0.03, tile_size=0.3, base=surface(albedo=(mix("#7f4a16", mix(mix(pith, flesh, q.wall), peel, rim), p.height.smoothstep(0, 0.05))) * (1 - 0.4 * vary * tile_random(p.id, seed=270).value),
    roughness=0.4 - 0.32 * juicy * q.wall + 0.1 * fine, height=(p.height + (0.03 * q.sac + 0.01) * q.wall + 0.008 * fine) * (0.4 + 1.2 * depth)))
