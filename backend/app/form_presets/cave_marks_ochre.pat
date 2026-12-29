# Cave wall marks, 2 m across: rows of dots, hand-wide strokes, combs, grids and rayed circles in red ochre and charcoal on lumpy pale rock
faded = 0.4        # how faded the marks are
@pixel(units=4, out="red blk")
def marks(x, y):
    rd, bk = 0, 0
    wx, wy = x + 0.03 * noise(x, y, 0.2, 0.2, 2451), y + 0.03 * noise(x, y, 0.2, 0.2, 2452)
    for m in range(3):
        for n in range(3):
            i, j = floor(wx) + m - 1, floor(wy) + n - 1
            a, b = i % 4, j % 4
            k = floor(6 * rnd(a, b, 2453))
            px, py = wx - i - 0.5 - 0.3 * (rnd(a, b, 2454) - 0.5), wy - j - 0.5 - 0.3 * (rnd(a, b, 2455) - 0.5)
            an = 0.9 * (rnd(a, b, 2456) - 0.5)
            u, v = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            d = 9
            if k == 0:
                f = clamp(round(u / 0.13), -3, 3)
                g = clamp(round(v / 0.15), 0, 1)
                d = hypot(u - 0.13 * f, v - 0.15 * g) - 0.022
            elif k == 1:
                f = clamp(round(u / 0.1), -2, 3)
                d = max(abs(u - 0.1 * f), abs(v - 0.02 * f) - 0.24)
            elif k == 2:
                d = max(abs(v + 0.2), abs(u) - 0.3)
                f = clamp(round(u / 0.11), -2, 2)
                d = min(d, max(abs(u - 0.11 * f), abs(v) - 0.21))
            elif k == 3:
                r, t = hypot(u, v), atan2(v, u) / 6.2832 * 11
                d = abs(r - 0.15)
                d = min(d, max(abs(t - round(t)) * 0.5712 * r, abs(r - 0.25) - 0.06))
            elif k == 4:
                f = clamp(round(u / 0.13), -2, 2)
                g = clamp(round(v / 0.13), -1, 2)
                d = min(max(abs(u - 0.13 * f), abs(v - 0.06) - 0.2), max(abs(v - 0.13 * g), abs(u) - 0.27))
            else:
                d = abs(v - 0.16 * abs((u / 0.2 - floor(u / 0.2)) - 0.5) * 2 + 0.08)
                d = max(d, abs(u) - 0.42)
                d = min(d, max(abs(v - 0.2 - 0.16 * abs((u / 0.2 - floor(u / 0.2)) - 0.5) * 2 + 0.08), abs(u) - 0.42))
            s = smoothstep(d + 0.008 * noise(x, y, 0.05, 0.05, 2457), 0.034, 0.018)
            if rnd(a, b, 2458) > 0.3:
                rd = max(rd, s)
            else:
                bk = max(bk, s)
    return rd, bk
s    = marks()
lump = warp(fbm(freq=4, octaves=7, gain=0.48, seed=2459), amount=0.06, freq=4, octaves=3, seed=2460)
d    = fine_detail(size=0.03, specks=0.35, pits=0.45, cracks=0.3, seed=2461)
rock = palette(colors=[(0, "#c2a680"), (0.5, "#b0946e"), (0.8, "#d2bc98"), (1, "#9a7f60")], size=0.3, seed=2462) * (0.55 + 0.9 * d.tone)
wearm = (0.8 * d.tone + 0.8 * lump - 0.2 - 0.45 * faded + 0.1).smoothstep(0, 0.3)
halo = s.red.blur(0.012)
col  = mix(rock, "#96371c", (0.25 * halo + s.red * wearm * 0.95).clamp())
col  = mix(col, "#2c2826", s.blk * wearm * 0.85)
fl   = fractures(mode="network", scale=3, width=0.004, wiggle=0.7, branches=0.6, seed=2463).depth
material(relief=.03, tile_size=2.0, base=surface(albedo=mix(col, "#5f4a36", fl * 0.6), roughness=0.88 + 0.05 * d.tone, height=lump * 0.9 + 0.06 * d.height - 0.05 * fl))
