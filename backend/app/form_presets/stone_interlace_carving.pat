# Carved interlace, 50 cm across: two-strand knotwork cut in high relief on red sandstone, bands passing over and under with a middle groove

worn = 0.35        # wear of the carving
@pixel(units=4, out="high id")
def knots(x, y):
    best, who = 0, 0
    a = 6.2832 / 4
    for q in range(4):
        up = q < 2
        s, t = (x, y) if up else (y, x)
        t += 2 * (q % 2)
        c = 0.62 * sin(a * 2 * s) * (1 if q % 2 == 0 else -1)
        for z in range(3):
            d0 = t - 4 * floor(t / 4) - 4 * (z - 1) - 1 - c
            sl = 0.62 * a * 2 * cos(a * 2 * s)
            e = abs(d0) / sqrt(1 + sl * sl)
            if e < 0.24:
                f = e / 0.24
                over = 0.5 + 0.5 * sin(a * 4 * s + 3.1416 * (q % 2) + (0 if up else 3.1416) + 0.8)
                h = 0.42 + 0.26 * over + 0.2 * sqrt(1 - f * f) - 0.12 * smoothstep(f, 0.24, 0.1) 
                if h > best:
                    best, who = h, q + 1
    return best, who
k = knots()
d = fine_detail(size=0.02, specks=0.5, pits=0.25, seed=1433)
rock_ = palette(colors=[(0, "#a4614a"), (0.45, "#b6745a"), (0.75, "#8e503e"), (0.93, "#c08a6a")], size=0.2, seed=1434) * (0.58 + 0.84 * d.tone)
peck = worley(scale=60, seed=1435)
ground_ = (k.high < 0.1) * 1.0
w = weather(k.high, amount=0.5, seed=1436)
sand = fbm(freq=110, octaves=4, gain=0.9, seed=1437)
stone = mix(rock_, "#5f3529", 0.4 * ground_ + 0.4 * w.grime * (1 - ground_)) * (0.8 + 0.4 * sand)
material(relief=0.035, tile_size=0.5, base=surface(albedo=stone, roughness=0.86 + 0.1 * d.tone, height=0.1 + 0.85 * k.high.blur(0.001 + 0.006 * worn) - 0.07 * ground_ * (0.45 - peck.f1).smoothstep(0, 0.3) + (0.03 + 0.05 * worn) * d.height + 0.03 * sand))
