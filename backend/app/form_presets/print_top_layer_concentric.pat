# 3D print, top layer in rings, 8 cm across: flat top of grey printed discs, filament laid in circles, small gaps at the turns, ironing sheen
gaps = 0.4         # gaps between the lines
gloss = 0.5        # how glossy it is
@pixel(units=1, out="height id a b t")
def discs(x, y):
    q = 368
    ys = y * 2
    j = floor(ys)
    xs = x * 2
    i = floor(xs)
    u, v = i % 2, j % 2
    a, b = xs - i - 0.5, ys - j - 0.5
    h = 0
    t = 0
    d, an = hypot(a, b), atan2(b, a)
    sq = max(abs(a), abs(b))
    l = d * 34 if d < 0.44 else (0.5 - sq) * 34 + 0.5
    n = floor(l)
    f = l - n - 0.5
    seam = smoothstep(abs(an * d - 0.02 * rnd(u, v, q + 1) - 0.012 * (n % 2)), 0.012, 0.003) * (d < 0.44)
    gp = smoothstep(rnd(n, u + 2 * v, q + 5) + 0.35 * noise(x, y, 0.08, 0.08, q), 1 - 0.35 * gaps, 1)
    h = 0.25 + 0.5 * sqrt(max(1 - (f / 0.52) ** 2, 0)) * (1 - 0.7 * gp) - 0.35 * seam
    if d < 0.44:
        h += 0.25
    t = 0.5 + 0.5 * cos(2 * an) if d < 0.44 else (0.2 if abs(a) > abs(b) else 0.8)
    return h, (1 + u + 2 * v) * (h > 0), a, b, t
p    = discs()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=378)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=388)
material(relief=0.0035, tile_size=0.08, base=surface(albedo=mix("#7f868d", "#b9bec2", 0.35 * p.t + 0.35 * p.height + 0.2 * soft + 0.1 * fine),
    roughness=((0.26 + 0.24 * p.t + 0.08 * fine) * (1.5 - gloss)).clamp(0.02, 1), height=p.height + 0.02 * fine))
