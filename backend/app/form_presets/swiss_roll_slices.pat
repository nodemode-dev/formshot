# Swiss roll slices, 30 cm across: rounds of yellow sponge rolled up with red jam and cream, brown skin, set close together
jam  = 0.5         # how much jam
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t s")
def rolls(x, y):
    q = 621
    ys = y * 4
    j = floor(ys)
    xs = x * 4
    i = floor(xs)
    u, v = i % 4, j % 4
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    a, b = a + 0.03 * (rnd(u, v, q + 1) - 0.5) + 0.006 * noise(x, y, 0.05, 0.05, q), b + 0.03 * (rnd(u, v, q + 2) - 0.5) + 0.006 * noise(x, y, 0.05, 0.05, q + 5)
    d, an = hypot(a, b), atan2(b, a) + 6.2832 * rnd(u, v, q + 3)
    an = an - 6.2832 * floor(an / 6.2832)
    w = 0.455 + 0.012 * sin(an * 2 + 5 * rnd(u, v, q + 4))
    if d < w:
        l = d / 0.15 - an / 6.2832
        f = l - floor(l)
        gone = smoothstep(d, 0.03, 0.05)
        c = smoothstep(f, 0.55, 0.59) * smoothstep(f, 1.0, 0.97) * gone
        s = smoothstep(f, 0.6, 0.63) * smoothstep(f, 0.74 + 0.16 * jam, 0.7 + 0.16 * jam) * gone
        t = c
        h = 0.55 + 0.1 * rnd(u, v, q + 5) - 0.05 * c + 0.05 * smoothstep(w - d, 0, 0.03)
        if w - d < 0.014:
            t = -1
    return h, (1 + u + 4 * v) * (h > 0), a, b, t, s
p    = rolls()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=629)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=640)
w    = worley(scale=110, bend=0.7, seed=647)
pore = (0.42 - w.f1).smoothstep(0, 0.25) * (tile_random(w.id, seed=656).value - 0.3).smoothstep(0, 0.1)
cake = ramp(0.45 * fine + 0.3 * soft + 0.3 * (1 - pore), [(0.2, "#c9923f"), (0.55, "#ecc878"), (0.9, "#f5e2ab")])
fill = p.t.clamp()
col  = mix(mix(cake, "#efe6d6", fill), "#9c1f2a", p.s)
col  = mix(col, "#8a5222", (-1 * p.t).clamp())
on   = p.height.smoothstep(0.05, 0.4)
material(relief=0.022, tile_size=0.3, base=surface(albedo=(mix("#59707a", col, on)) * (1 - 0.4 * vary * tile_random(p.id, seed=664).value),
    roughness=mix(mix(0.82, 0.4, fill), 0.15, p.s), height=(p.height + (1 - fill) * (0.08 * fine - 0.2 * pore) * on) * (0.4 + 1.2 * depth)))
