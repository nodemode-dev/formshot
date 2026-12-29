# Tagliatelle nests, 24 cm across: ribbons of egg pasta wound into round nests, set out in rows, semolina between
semolina = 0.5     # semolina on the board
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t")
def nests(x, y):
    q = 772
    ys = y * 3
    j = floor(ys)
    xs = x * 3
    i = floor(xs)
    u, v = i % 3, j % 3
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    d = hypot(a, b)
    an = atan2(b, a)
    wob = 0.03 * sin(3 * an + 6 * rnd(u, v, q + 3)) + 0.02 * sin(7 * an + 6 * rnd(u, v, q + 4))
    d2 = d + wob
    for k in range(5):
        ph = 6.2832 * rnd(u * 7 + v, k, q)
        ec = 0.035 + 0.02 * rnd(u * 7 + v, k + 9, q)
        d3 = d2 + ec * cos(an - ph) + 0.012 * sin(an * 4 + ph)
        w = (d3 * 21 + k * 0.37)
        f = w - floor(w) - 0.5
        ringno = floor(w)
        up = 0.5 + 0.5 * sin(an * (2 + k % 2) + ph + ringno * 1.7)
        ok = smoothstep(d3, 0.47, 0.45) * smoothstep(d3, 0.06, 0.09) * smoothstep(abs(f), 0.42, 0.34)
        hh = ok * (0.18 + 0.34 * sin(3.14 * clamp((d3 - 0.03) / 0.45, 0, 1)) + 0.34 * up + 0.07 * (1 - abs(f) * 2))
        if hh > h:
            h, t = hh, rnd(ringno, k + 7 * u + 31 * v, q + 5)
    return h, (1 + u + 3 * v) * (h > 0), a, b, t
p    = nests()
fine = fbm(freq=90, octaves=4, gain=0.85, seed=781)
grit = scatter(count=int(2600 * semolina + 60), size=0.003, scale=(0.3, 1), outline="natural", seed=789)
col  = mix("#cf9538", "#f5d588", 0.35 * p.t + 0.45 * p.height + 0.2 * fine)
on   = p.height.smoothstep(0.03, 0.12)
wood = mix("#8a5f3c", "#a87a50", aniso_noise(scale=(200, 5), octaves=4, gain=0.7, seed=800))
material(relief=0.07, tile_size=0.24, base=surface(albedo=(mix(mix(wood, "#ecd9a4", grit.height.smoothstep(0.1, 0.4)), mix("#754b18", col, p.height.smoothstep(0.1, 0.55)), on)) * (1 - 0.4 * vary * tile_random(p.id, seed=807).value),
    roughness=mix(0.75, 0.5 + 0.15 * fine, on), height=(p.height + 0.03 * grit.height * (1 - on) + 0.006 * fine) * (0.4 + 1.2 * depth)))
