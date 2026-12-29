# Liquorice wheels, 18 cm across: black liquorice laces coiled into flat wheels with a coloured sugar bead in the middle
shine = 0.5        # oily shine
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t s")
def coils(x, y):
    q = 658
    ys = y * 4
    j = floor(ys)
    xs = x * 4
    i = floor(xs)
    u, v = i % 4, j % 4
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    a, b = a + 0.03 * (rnd(u, v, q + 1) - 0.5), b + 0.03 * (rnd(u, v, q + 2) - 0.5)
    d, an = hypot(a, b), atan2(b, a) + 6.2832 * rnd(u, v, q + 3)
    an = an - 6.2832 * floor(an / 6.2832)
    if d < 0.09:
        t = 1
        h = 0.3 + 0.6 * sqrt(1 - (d / 0.09) ** 2)
    else:
        l = d / 0.075 - an / 6.2832
        n = floor(l)
        f = l - n - 0.5
        if n < 5 and n > -1:
            cord = sqrt(max(1 - (f / 0.52) ** 2, 0))
            s = 0.5 + 0.5 * cos((f * 5 + an * 0.0) * 6.28)
            h = 0.2 + 0.45 * cord + 0.05 * sin(an * 3 + n * 2)
    return h, (1 + u + 4 * v) * (h > 0), a, b, t, s
p    = coils()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=668)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=678)
bead = ramp(tile_random(p.id, seed=688).value, [(0, "#e8788f"), (0.3, "#f0c63c"), (0.55, "#5fa8d6"), (0.8, "#ef8f3a")], interpolation="constant")
on   = p.height.smoothstep(0.02, 0.2)
black = mix("#231f20", "#413a3b", 0.5 * soft + 0.3 * fine + 0.2 * p.s)
paper = mix("#e5d2cf", "#f0e2de", 0.6 * soft + 0.4 * fine)
material(relief=0.035, tile_size=0.18, base=surface(albedo=(mix(paper * (1 - 0.4 * on.blur(0.012)), mix(black, bead * (0.8 + 0.3 * fine), p.t), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=698).value),
    roughness=mix(0.8, mix(0.5 - 0.34 * shine + 0.15 * soft, 0.45, p.t), on), height=(p.height + 0.04 * p.s * on * (1 - p.t) + 0.008 * fine) * (0.4 + 1.2 * depth)))
