# Spotted eagle ray, 1 m across: white dots, commas and open rings on smooth midnight skin
wet = 0.7          # wet shine
@pixel(units=10, out="mark")
def marks(x, y):
    best = 0
    a, b = x + 0.12 * noise(x, y, 0.9, 0.9, 1441), y + 0.12 * noise(x, y, 0.9, 0.9, 1442)
    for g in range(9):
        i, j = floor(a) + g % 3 - 1, floor(b) + floor(g / 3) - 1
        u, v = i % 10, j % 10
        dx, dy = a - i - 0.5 * (j % 2) - 0.25 - 0.25 * rnd(u, v, 1443), b - j - 0.35 - 0.3 * rnd(u, v, 1444)
        d, k = hypot(dx, dy * 1.1), rnd(u, v, 1445)
        th = atan2(dy, dx) + 6.28 * rnd(u, v, 1446)
        r = 0.14 + 0.1 * rnd(u, v, 1447)
        m = smoothstep(d, r, r - 0.04)
        if k > 0.72:
            m = smoothstep(abs(d - r * 1.2), 0.065, 0.03) * smoothstep(sin(th), -0.95, -0.7)
        elif k > 0.6:
            m = max(smoothstep(abs(d - r * 1.35), 0.05, 0.02), smoothstep(d, 0.07, 0.04))
        best = max(best, m)
    return best
m    = marks()
soft = fbm(freq=3, octaves=7, gain=0.6, seed=1451)
fine = fbm(freq=100, octaves=4, gain=0.85, seed=1452)
skin = mix("#262d38", "#46566a", 0.6 * soft + 0.4 * fine)
col  = mix(skin, mix("#c9d0cf", "#eeeee6", soft), m)
material(relief=0.006, tile_size=1, base=surface(albedo=col, roughness=(0.6 - 0.45 * wet + 0.16 * fine).clamp(0.08, 1), height=0.7 * soft + 0.06 * fine + 0.04 * m))
