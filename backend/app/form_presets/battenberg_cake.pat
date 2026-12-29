# Battenberg cake slices, 24 cm across: pink and yellow sponge squares glued with apricot jam and wrapped in marzipan
jam  = 0.5         # how thick the jam is
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t")
def slices(x, y):
    q = 459
    ys = y * 3
    j = floor(ys)
    xs = x * 3
    i = floor(xs)
    u, v = i % 3, j % 3
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    a, b = a + 0.012 * (rnd(u, v, q + 1) - 0.5) + 0.004 * noise(x, y, 0.02, 0.02, q), b + 0.012 * (rnd(u, v, q + 2) - 0.5) + 0.004 * noise(x, y, 0.02, 0.02, q + 5)
    m = max(abs(a), abs(b))
    e = -box(a, b, 0.475, 0.475, 0.05)
    if e > 0:
        h = 0.6 + 0.1 * rnd(u, v, q + 3)
        jm = 0.008 + 0.022 * jam
        g = min(min(abs(a), abs(b)), abs(m - 0.4))
        t = 1 if (a > 0) != (b > 0) else 2
        if g < jm:
            t = 3
            h -= 0.12
        if m > 0.4 + jm * 0.8:
            t = 4
            h += 0.1 * smoothstep(e, 0, 0.03)
    return h, (1 + u + 3 * v) * (h > 0), a, b, t
p    = slices()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=470)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=477)
w    = worley(scale=100, bend=0.7, seed=486)
pore = (0.42 - w.f1).smoothstep(0, 0.25) * (tile_random(w.id, seed=494).value - 0.3).smoothstep(0, 0.1)
cake = (p.t - 2.5).smoothstep(0.02, 0)
sp   = 0.4 * fine + 0.3 * soft + 0.3 * (1 - pore)
col  = mix(mix("#d97f8b", "#f2b3b4", sp), mix("#dfb25a", "#f3d98f", sp), (p.t - 1.5).smoothstep(0, 0.01))
col  = mix(col, "#b4591c", (p.t - 2.5).smoothstep(0, 0.01))
col  = mix(col, mix("#e2c06a", "#f0d991", 0.5 * soft + 0.5 * fine), (p.t - 3.5).smoothstep(0, 0.01))
on   = p.height.smoothstep(0.05, 0.4)
material(relief=0.02, tile_size=0.24, base=surface(albedo=(mix("#6b5648", col, on)) * (1 - 0.4 * vary * tile_random(p.id, seed=505).value),
    roughness=0.8 - 0.6 * (p.t - 2.5).smoothstep(0, 0.01) * (3.5 - p.t).smoothstep(0, 0.01), height=(p.height + cake * (0.1 * fine - 0.25 * pore) * on) * (0.4 + 1.2 * depth)))
