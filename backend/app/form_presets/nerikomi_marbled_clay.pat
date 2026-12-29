# Nerikomi, coloured clays, 20 cm across: sliced blocks of layered white, blue and brown clay pressed edge to edge, bent stripes and squares
bent = 0.5         # how much the pattern bent when pressed
gloss = 0.5        # how glossy it is
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t s")
def slabs(x, y):
    q = 208
    ys = y * 5 + 0.37
    j = floor(ys)
    xs = x * 5 + 0.37
    i = floor(xs)
    u, v = i % 5, j % 5
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    k = bent * 0.09
    a = a + k * noise(x, y, 0.11, 0.11, q + 3) + 0.006 * noise(x, y, 0.03, 0.03, q)
    b = b + k * noise(x, y, 0.11, 0.11, q + 4) + 0.006 * noise(x, y, 0.03, 0.03, q + 1)
    kind = floor(rnd(u, v, q + 1) * 4)
    if rnd(u, v, q + 2) > 0.5:
        a, b = b, -a
    if kind < 0.5:
        l = max(abs(a), abs(b)) * 9
    elif kind < 1.5:
        l = (a + 0.5) * 7
    elif kind < 2.5:
        l = hypot(a + 0.5, b + 0.5) * 6
    else:
        l = abs(a) * 5 + b * 5 + 6
    n = floor(l + 9 * rnd(u, v, q + 3) * 0)
    t = (n * 1 + floor(rnd(u, v, q + 4) * 4)) % 4
    s = 0.5 - max(abs(xs - i - 0.5), abs(ys - j - 0.5))
    h = 0.5
    return h, (1 + u + 5 * v) * (h > 0), a, b, t, s
p    = slabs()
hue  = mix(mix(mix("#ebe5d8", "#355f8c", p.t.clamp()), "#dfc7a2", (p.t - 1).clamp()), "#6b4230", (p.t - 2).clamp())
soft = fbm(freq=6, octaves=6, gain=0.62, seed=218)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=228)
join_ = p.s.smoothstep(0.018, 0.004)
material(relief=0.0025, tile_size=0.2, base=surface(albedo=(hue * (0.86 + 0.12 * fine + 0.08 * soft) * (1 - 0.18 * join_)) * (1 - 0.4 * vary * tile_random(p.id, seed=238).value),
    roughness=((0.42 + 0.14 * fine) * (1.5 - gloss)).clamp(0.02, 1), height=0.6 + 0.2 * soft + 0.06 * fine - 0.12 * join_ + 0.02 * p.t))
