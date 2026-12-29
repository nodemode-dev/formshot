# Whale shark skin, 3 m across: pale bars and rows of dots laid out like a checkerboard on blue-grey, raised ridges
glow = 0.8         # paleness of the pattern
@pixel(units=6, out="mark ridge")
def board(x, y):
    a = x + 0.13 * noise(x, y, 1.5, 1.5, 1601)
    b = y + 0.13 * noise(x, y, 1.5, 1.5, 1602)
    i, j = floor(a) % 6, floor(b * 2) % 12
    p, q = a - floor(a) - 0.5, b * 2 - floor(b * 2) - 0.5
    bar = smoothstep(abs(p), 0.05, 0.028) * smoothstep(noise(x, y, 0.4, 0.4, 1603), -0.7, -0.4)
    m = 0
    for k in range(3):
        c = (k - 1) * 0.29 + 0.08 * (rnd(i, j, 1604 + k) - 0.5)
        r = 0.065 + 0.05 * rnd(i, j, 1610 + k)
        dx = p - 0.5 - c
        dx = dx - round(dx)
        m = max(m, smoothstep(hypot(dx, (q - 0.16 * (rnd(i, j, 1620 + k) - 0.5)) * 0.5), r, r - 0.035))
    return max(bar * 0.8, m), exp(-((min(p + 0.5, 0.5 - p) / 0.06) ** 2)) * (i % 3 == 0)
m    = board()
soft = fbm(freq=3, octaves=7, gain=0.6, seed=1631)
fine = fbm(freq=110, octaves=4, gain=0.85, seed=1632)
skin = mix("#2f4252", "#5d788a", 0.6 * soft + 0.35 * fine)
col  = mix(skin, mix("#c4cfcd", "#eceee6", fine), m.mark * glow)
scar = scratches(count=30, length=(0.03, 0.12), width=0.0012, angle_spread=180, curve=0.4, seed=1633)
material(relief=0.008, tile_size=3, base=surface(albedo=mix(col, "#93a4ac", scar * 0.4), roughness=0.5 + 0.15 * fine, height=0.5 * soft + 0.07 * fine + 0.02 * m.mark))
