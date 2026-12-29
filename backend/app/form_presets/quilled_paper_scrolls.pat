# Quilled paper, 16 cm across: strips of coloured paper on edge, rolled into coils and teardrops and glued tight on card
loose = 0.5        # how loose the coils are
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t")
def coil(x, y):
    q = 638
    ys = y * 6
    j = floor(ys)
    xs = x * 6 - 0.5 * (j % 2)
    i = floor(xs)
    u, v = i % 6, j % 6
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    j2 = floor(y * 6)
    g = 6.2832 * rnd(u, v, q + 2)
    sz = 0.47 + 0.02 * rnd(u, v, q + 3)
    a2, b2 = a * cos(g) + b * sin(g), b * cos(g) - a * sin(g)
    kind = rnd(u, v, q + 4)
    r = hypot(a, b)
    if kind > 0.5:
        r = hypot(a2, b2 * 1.0) * (1 + 0.32 * smoothstep(a2, -0.1, 0.45) * abs(sin(atan2(b2, a2)))) 
    of = 0.13 * loose * rnd(u, v, q + 5)
    c = 1 - clamp(r / sz, 0, 1)
    r2 = r + of * c * cos(atan2(b2, a2)) * 1.4
    an = atan2(b, a) / 6.2832
    if r < sz:
        l = r2 / 0.062 - an
        f = abs(l - floor(l) - 0.5)
        edge = smoothstep(sz - r, 0.03, 0.02)
        st = max(smoothstep(f, 0.3, 0.4) * smoothstep(r2, 0.03, 0.05), edge)
        t = st
        h = 0.1 + 0.8 * st
    return h, (1 + u + 6 * v) * (h > 0), a, b, t
p    = coil()
hue  = ramp(tile_random(p.id, seed=648).value, [(0, "#d2476a"), (0.17, "#e88b3f"), (0.33, "#edc453"), (0.5, "#5fa77f"), (0.67, "#3f83ad"), (0.84, "#7b5aa0")], interpolation="constant")
fine = fbm(freq=110, octaves=4, gain=0.9, seed=658)
material(relief=0.035, tile_size=0.16, base=surface(albedo=(mix(mix("#dfd8c9", "#ece6da", fine) * (0.7 + 0.3 * (1 - p.t.blur(0.006))), hue * (0.85 + 0.25 * fine), p.t)) * (1 - 0.4 * vary * tile_random(p.id, seed=668).value),
    roughness=0.85, height=(p.height + 0.02 * fine + 0.03 * tile_random(p.id, seed=678).value * p.t) * (0.4 + 1.2 * depth)))
