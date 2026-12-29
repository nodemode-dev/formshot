# Peanut figure tamo ash, 50 cm across: closed pod-shaped loops within loops over straw yellow, a topographic map in wood
loops = 0.65  # strength of the lines
@pixel(units=8, out="line top")
def pods(x, y):
    f = 0
    for m in range(-1, 2):
        for n in range(-1, 2):
            i, j = floor(x) + m, floor(y) + n
            u, v = i % 8, j % 8
            for k in range(2):
                dx, dy = x - i - rnd(u, v, 771 + k), (y - j - rnd(u, v, 773 + k)) * 0.62
                s = 0.16 + 0.2 * rnd(u, v, 775 + k)
                f += (0.4 + 0.8 * rnd(u, v, 777 + k)) * exp(-(dx * dx + dy * dy) / s / s)
    p = f * 6 + 0.5 * noise(x, y, 2.6, 5, 779) + 0.05 * fbm(x, y, 0.2, 0.4, 780, 4)
    s = p - floor(p)
    return smoothstep(s, 0.05, 0.75) * (1 - smoothstep(s, 0.86, 1)), clamp(f, 0, 1.5) / 1.5
f    = pods()
fib  = aniso_noise(scale=(250, 7), octaves=4, gain=0.72, seed=5660)
t    = (0.7 - 0.75 * loops * f.line + 0.3 * (fib - 0.5) + 0.2 * f.top).clamp()
wood = ramp(t, [(0.05, "#7a5428"), (0.35, "#ad8449"), (0.65, "#d9bb83"), (1, "#eedcae")])
material(relief=0.0007, tile_size=0.5, base=surface(albedo=wood, roughness=0.22 + 0.12 * f.line, height=0.45 + 0.2 * f.top + 0.08 * (1 - f.line) + 0.04 * fib))
