# Pearl inlaid rosewood, 30 cm across: shimmering shell flowers, buds and tiny lozenges sunk into dark polished rosewood
lustre= 0.6  # rainbow in the shell
polish= 0.6  # polish of the wood
@pixel(units=2, out="d who")
def inlay(x, y):
    best, who = 9, 0
    for g in range(2):
        i, j = round(x - 0.5 * g), round(y - 0.5 * g)
        dx, dy = x - i - 0.5 * g, y - j - 0.5 * g
        if g > 0.5:
            dx, dy = (dx + dy) * 0.70711, (dx - dy) * 0.70711
        r = hypot(dx, dy)
        n = 8 - 2 * g
        a = atan2(dy, dx) / 6.28319 * n
        m = round(a)
        f = (a - m) * 6.28319 / n
        p, q = r * cos(f), r * sin(f)
        S = 0.21 - 0.03 * g
        c = max(hypot(p - S * 0.62, q * (1.9 - 0.3 * g)) - S * 0.36, -1)
        if c < best:
            best, who = c, 1 + (m % n) + 10 * (g + 2 * (i % 2) + 4 * (j % 2))
        c = r - S * 0.16
        if c < best:
            best, who = c, 9 + 10 * (g + 2 * (i % 2) + 4 * (j % 2))
    for g in range(2):
        a, b = x, y
        if g > 0.5:
            a, b = y, x
        z = b * 9
        c = (abs(a - round(a - 0.5) - 0.5) * 1.7 + abs(z - round(z)) / 9 - 0.03) * 0.6
        if c < best and abs(b - round(b - 0.5) - 0.5) > 0.27:
            best, who = c, 100 + round(z) % 18 + 20 * g
    return best, who
f    = inlay()
shell = f.d.smoothstep(0.004, 0)
r    = tile_random(f.who, seed=1223).value
sheen = warp(fbm(freq=7, octaves=4, gain=0.55, seed=3121), amount=0.05, freq=6, seed=4035)
silk = aniso_noise(scale=(30, 160), octaves=3, seed=5398)
pearl = mix("#dcd8cf", ramp((sheen + 0.6 * r - 0.3).fract(), [(0, "#d9a9b4"), (0.25, "#e6dcc4"), (0.5, "#a9cdb9"), (0.75, "#a4b8d6"), (1, "#d9a9b4")]), lustre) * (0.82 + 0.3 * silk)
g    = warp(aniso_noise(scale=(60, 2), octaves=4, gain=0.7, seed=3592), amount=0.03, freq=3, octaves=2, seed=6834)
wood = ramp(g, [(0.2, "#291511"), (0.5, "#55281c"), (0.8, "#814a33")])
edge = (0.012 - f.d.abs()).smoothstep(0, 0.01)
material(relief=0.0004, tile_size=0.3, base=surface(albedo=mix(mix(wood, "#211310", edge * 0.7), pearl, shell), roughness=mix(0.4 - 0.28 * polish + 0.06 * g, 0.14, shell), height=0.5 + 0.05 * g * (1 - shell) + 0.04 * shell - 0.05 * edge))
