# Cord-marked pottery, 16 cm across: ancient low-fired jar rolled with twisted cord, rows of slanting rope prints, a pinched band, soot
soot = 0.4         # black fire clouds
depth = 0.5        # depth of the relief
@pixel(units=8, out="dent band")
def cords(x, y):
    j = floor(y)
    f = y - j
    m = j % 8
    if m == 3 or m == 7:
        u = x * 1.5
        c = abs(fract(u) - 0.5)
        return 0.5 * smoothstep(hypot(c * 1.5, (f - 0.5) * 1.3), 0.45, 0.15), 0.6 * sin(3.1416 * f)
    s = 1 if m % 2 > 0.5 else -1
    w = x * 3 + s * f * 1.4 + 0.1 * noise(x, y, 0.8, 0.8, 543)
    i = floor(w)
    a = w - i - 0.5
    st = f * 6.5 + a * 1.4 * s + 3 * rnd(i % 24, m, 553)
    st = abs(st - floor(st) - 0.5)
    k = smoothstep(abs(a), 0.42, 0.22) * smoothstep(min(f, 1 - f), 0.02, 0.1)
    return k * (0.55 + 0.45 * smoothstep(st, 0.42, 0.2)) * (0.75 + 0.35 * rnd(i % 24, m, 5)), 0
p    = cords()
d    = fine_detail(size=0.03, specks=0.5, pits=0.5, cracks=0.3, seed=563)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=573)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=583)
cloud = (warp(fbm(freq=3, octaves=6, gain=0.6, seed=593), amount=0.1, seed=603) - 0.72 + 0.4 * soot).smoothstep(0, 0.2)
material(relief=0.009, tile_size=0.16, base=surface(albedo=mix(ramp(0.6 * soft + 0.3 * (1 - p.dent) + 0.15 * fine, [(0.15, "#6f4a33"), (0.5, "#a0714f"), (0.9, "#c79d76")]), "#38302c", cloud * 0.8) * (0.55 + 0.9 * d.tone),
    roughness=0.9, height=(0.65 - 0.5 * p.dent + 0.4 * p.band + 0.1 * soft + 0.06 * d.height) * (0.4 + 1.2 * depth)))
