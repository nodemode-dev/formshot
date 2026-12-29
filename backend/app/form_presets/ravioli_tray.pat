# Fresh ravioli, 24 cm across: pillows of egg pasta filled and crimped, zigzag cut edges, laid out on a floured tray
flour = 0.5        # flour on the tray and pasta
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
@pixel(units=1, out="height id a b t s")
def pillow(x, y):
    q = 475
    ys = y * 5
    j = floor(ys)
    xs = x * 5
    i = floor(xs)
    u, v = i % 5, j % 5
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t, s = 0, 0
    a, b = a + 0.05 * (rnd(u, v, q + 1) - 0.5), b + 0.05 * (rnd(u, v, q + 2) - 0.5)
    an = 0.24 * (rnd(u, v, q + 3) - 0.5)
    a, b = a * cos(an) + b * sin(an), b * cos(an) - a * sin(an)
    zg = 0.012 * abs(2 * fract((a + b) * 14) - 1) + 0.012 * abs(2 * fract((a - b) * 14) - 1)
    e = 0.43 - max(abs(a), abs(b)) + zg
    if e > 0:
        f = 1 - (abs(a) / 0.31) ** 2.6 - (abs(b) / 0.31) ** 2.6
        fil = max(f, 0) ** 0.5
        cr = smoothstep(e, 0.02, 0.04) * smoothstep(e, 0.12, 0.09)
        t = 1
        s = cr * (0.5 + 0.5 * cos((a if abs(b) > abs(a) else b) * 95))
        h = 0.24 + 0.08 * rnd(u, v, q + 4) + 0.55 * fil - 0.1 * s
    return h, (1 + u + 5 * v) * (h > 0), a, b, t, s
p    = pillow()
r    = tile_random(p.id, seed=482).value
soft = fbm(freq=6, octaves=6, gain=0.62, seed=491)
fine = fbm(freq=90, octaves=4, gain=0.85, seed=499)
wr   = fbm(freq=18, octaves=4, gain=0.6, mode="ridged", seed=510)
dough = mix("#d9ac57", "#f3d795", 0.3 * r + 0.4 * soft + 0.3 * p.height)
dust = (0.6 * fine + 0.4 * soft - 0.62 + 0.3 * flour).smoothstep(0, 0.2)
tray = mix("#8c6a45", "#a98459", aniso_noise(scale=(6, 140), octaves=4, gain=0.7, seed=517))
material(relief=0.05, tile_size=0.24, base=surface(albedo=(mix(mix(tray, "#ece3d0", (dust * 1.4).clamp()), mix(dough * (1 - 0.25 * p.s), "#f0e8d6", dust * 0.7), p.t)) * (1 - 0.4 * vary * tile_random(p.id, seed=526).value),
    roughness=mix(0.8, 0.5 + 0.25 * dust, p.t), height=(p.height + 0.03 * wr * p.t + 0.02 * dust + 0.006 * fine) * (0.4 + 1.2 * depth)))
