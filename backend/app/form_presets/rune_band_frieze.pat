# Rune bands, 1 m across: rows of invented letters chiselled between double lines in green slate, red pigment left in the cuts
paint = 0.6        # pigment left in the letters
@pixel(units=12, out="cut band")
def letters(x, y):
    p = y / 3
    j = floor(p)
    b = (p - j) * 3
    ru = min(abs(b - 0.12), abs(b - 0.3))
    ru = min(ru, min(abs(b - 2.88), abs(b - 2.7)))
    best = ru + 0.05
    xx = x + 0.5 * (j % 2)
    i = floor(xx)
    ii = i % 12
    u, v = xx - i - 0.5, (b - 1.5) / 1.5
    v *= 1.45
    k = ii + 12 * j
    if b > 0.45 and b < 2.55:
        c = 9
        d, t = line(u, v, -0.22, -0.8, -0.22, 0.8)
        c = d
        a = floor(rnd(k, 1, 951) * 6)
        s1 = -0.8 + 0.4 * floor(rnd(k, 2, 951) * 3)
        d, t = line(u, v, -0.22, s1, 0.24, s1 + 0.4)
        c = min(c, d)
        if a < 2:
            d, t = line(u, v, 0.24, s1 + 0.4, -0.22, s1 + 0.8)
            c = min(c, d)
        if a > 1 and a < 4:
            d, t = line(u, v, 0.24, -0.8, 0.24, 0.8)
            c = min(c, d)
        if a > 3:
            d, t = line(u, v, 0.24, s1 + 0.4, 0.24, 0.8)
            c = min(c, d)
        if a == 5 or a == 1:
            c = min(c, hypot(u - 0.2, v - 0.62) - 0.02)
        best = min(best, c)
    best += 0.02 * noise(x, y, 0.3, 0.3, 952)
    return smoothstep(best, 0.12, 0.03), j
c    = letters()
d    = fine_detail(size=0.03, specks=0.35, pits=0.35, cracks=0.4, seed=953)
clv  = aniso_noise(scale=(6, 60), octaves=6, gain=0.65, seed=954)
soft = fbm(freq=4, octaves=6, seed=955)
st   = mix("#4a5a50", "#7a8a78", (0.6 * clv + 0.5 * soft - 0.05).clamp()) * (0.6 + 0.8 * d.tone)
pig  = (c.cut.smoothstep(0.35, 0.6) * (fbm(freq=18, octaves=5, gain=0.7, seed=956) - 0.75 + 0.6 * paint).smoothstep(0, 0.1))
material(relief=0.018, tile_size=1.0, base=surface(albedo=mix(mix(st, "#2f3a34", c.cut * 0.45), "#a83a28", pig * 0.85), roughness=0.74 + 0.12 * d.tone, height=0.7 + 0.1 * clv + 0.08 * d.height + 0.05 * soft - 0.42 * c.cut))
