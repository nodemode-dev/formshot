# Laser-cut leather, 20 cm across: white kid leather cut through in a lattice of leaf rosettes, saffron silk underneath, faintly scorched edges
scorch = 0.4       # scorched edges
@pixel(units=4, out="hole e")
def lattice(x, y):
    e = -9
    for k in range(2):
        a, b = x - floor(x + 0.5 * k) - 0.5 + 0.5 * k, y - floor(y + 0.5 * k) - 0.5 + 0.5 * k
        d, th = hypot(a, b), atan2(b, a)
        n = 8 - 4 * k
        t = th / 6.2832 * n + 0.5 * k
        f = (t - floor(t) - 0.5) * 6.2832 / n
        l, s = d * cos(f), abs(d * sin(f))
        lo, hi = 0.1, 0.39 - 0.12 * k
        q = clamp((l - lo) / (hi - lo), 0, 1)
        w = (0.058 + 0.02 * k) * sin(3.14159 * q ** 0.8)
        e = max(e, min(w - s, min(l - lo, hi - l)))
        e = max(e, 0.045 - d)
        m = 16 - 8 * k
        g = th / 6.2832 * m
        g = (g - floor(g) - 0.5) * 6.2832 / m
        r = 0.455 - 0.2 * k
        if k == 0:
            e = max(e, 0.026 - hypot(d * cos(g) - r, d * sin(g)))
    return smoothstep(e, -0.004, 0.006), e
c    = lattice()
gr   = worley(scale=120, bend=0.6, seed=2901).border.smoothstep(0, 0.16)
soft = fbm(freq=4, octaves=7, gain=0.6, seed=2902)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=2903)
silk = aniso_noise(scale=(12, 220), octaves=3, gain=0.7, seed=2905)
wh   = mix("#dcd6ca", "#f0ece4", 0.5 * soft + 0.3 * gr + 0.2 * fine)
wh   = mix(wh, "#8a5f3c", (c.e + 0.022).smoothstep(0, 0.022) * scorch)
under = mix("#c9801c", "#f0b845", 0.6 * silk + 0.4 * soft)
material(relief=0.018, tile_size=0.2, base=surface(albedo=mix(wh, under * 0.85, c.hole), roughness=mix(0.52 + 0.1 * fine, 0.34 + 0.2 * silk, c.hole), height=0.9 * (1 - c.hole) + 0.03 * gr * (1 - c.hole) + 0.08 * silk * c.hole))
