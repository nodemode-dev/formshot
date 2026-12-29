# Coil springs, 10 cm across: compression springs standing in a row, round wire winding up in front and down behind, blued steel
@pixel(units=4, out="height id back")
def form(x, y):
    i = floor(x)
    u = (x - i - 0.5) / 0.4
    if abs(u) > 1.12:
        return 0, 0, 0
    p = 2.0
    z, me, b = 0, 0, 0
    uu = clamp(u, -1, 1)
    a = asin(uu) / 6.2832
    for k in range(2):
        t = (y + 4 * rnd(i, 1, 421)) * p - (a if k == 0 else 0.5 - a)
        n = round(t)
        d = (t - n) / p
        slope = 0.0
        w = 0.085
        ex = max(abs(u) - 1, 0) * 0.4
        q = hypot(d * (1 - 0.35 * uu * uu), ex) / w
        if q < 1:
            h = 0.5 + (0.38 if k == 0 else -0.38) * sqrt(1 - uu * uu * 0.98) + 0.2 * sqrt(1 - q * q)
            if h > z:
                z, me, b = h, 1 + (n + 8) % 8 + 8 * i, k
    return z, me, b
m    = form()
blue = 0.6         # blue temper colour
r    = tile_random(m.id, seed=428).value
on   = m.height.threshold(0.05)
fine = fbm(freq=90, octaves=3, gain=0.85, seed=435)
soft = fbm(freq=5, octaves=7, gain=0.64, seed=442)
tone = (soft + 0.15 * r).clamp()
steel = mix(mix("#a7aaad", "#dfe1e2", 0.5 * fine + 0.5 * r), ramp(tone, ["#c8a878", "#a98aa4", "#8492c4", "#9ab2cc"]), blue)
material(relief=0.09, tile_size=0.1, base=surface(albedo=mix("#2a2826", mix(steel, "#85837f", m.back * 0.6), on), metallic=on, roughness=mix(0.85, 0.16 + 0.12 * fine + 0.2 * m.back, on), height=m.height))
