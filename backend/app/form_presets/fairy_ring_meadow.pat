# Fairy ring, 2 m across: red capped mushrooms with white warts standing in a circle on short grass, darker lush turf inside the ring
caps_ = 0.6        # size of the mushrooms
@pixel(units=2, out="height t u1 v1 lush")
def ring(x, y):
    best, tt, uu, vv = 0, 0, 0, 0
    bx, by = x - floor(x) - 0.5, y - floor(y) - 0.5
    k = floor(x) % 2 + 2 * (floor(y) % 2)
    r, a = hypot(bx, by), atan2(by, bx) / 6.2832
    n = 13 + k
    for m in range(5):
        i = floor(a * n) + m - 2
        w = i % n
        an = (i + 0.5 + 0.5 * (rnd(w, k, 861) - 0.5)) / n * 6.2832
        rr = 0.33 + 0.05 * (rnd(w, k, 862) - 0.5)
        px, py = bx - rr * cos(an), by - rr * sin(an)
        sz = (0.028 + 0.036 * rnd(w, k, 863)) * (0.6 + 0.7 * caps_)
        d = hypot(px, py) / sz
        if d < 1 and rnd(w, k, 864) > 0.08:
            hh = 0.45 + 6 * sz * sqrt(1 - d * d)
            if hh > best:
                best, tt, uu, vv = hh, d, px / sz * 2 + 9 * rnd(w, k, 865), py / sz * 2
    lush = smoothstep(r + 0.03 * noise(x, y, 0.1, 0.1, 866), 0.36, 0.28)
    return best, tt, uu, vv, lush
s    = ring()
on   = s.height.smoothstep(0.1, 0.2)
@pixel(units=1, out="d")
def warts(x, y):
    a, b = s.u1(x, y), s.v1(x, y)
    i, j = floor(a), floor(b)
    return smoothstep(hypot(a - i - 0.3 - 0.4 * rnd(i, j, 867), b - j - 0.3 - 0.4 * rnd(i, j, 868)), 0.24, 0.17)
wr   = warts().d * on
g1   = plants(habit="grass", count=3600, size=0.06, leaf=0.0042, fullness=0.16, dead=0.12, seed=869)
g2   = plants(habit="grass", count=3000, size=0.045, leaf=0.0035, fullness=0.16, dead=0.05, seed=870)
h1, h2 = (g1.height * 4.8).clamp(), (g2.height * 4.3).clamp()
soft = fbm(freq=6, octaves=6, gain=0.6, seed=871)
r    = tile_random(g1.id, seed=872).value
grass = mix("#4f7a2c", "#b4cc64", (0.6 * r + 0.6 * h1 + 0.25 * g1.tip + 0.2 * soft - 0.15).clamp())
grass = mix(mix("#33471f", grass, max(h1, 0.75 * h2).smoothstep(0.02, 0.5)), "#2f6a34", s.lush * 0.4)
cap  = mix("#c8301f", "#e0542f", (1 - s.t).clamp() * 0.8 + 0.2 * soft)
cap  = mix(cap, "#8a241a", s.t.smoothstep(0.85, 1) * 0.6)
material(relief=0.04, tile_size=2.0, base=surface(albedo=mix(grass, mix(cap, "#efe8d8", wr), on), roughness=mix(0.85, 0.28 + 0.4 * wr, on), height=mix(0.35 * max(h1, 0.85 * h2) + 0.08 * soft, s.height + 0.04 * wr, on)))
