# Flower-perforated sheet, 20 cm across: decorative screen punched with six petals round a dot, small drops between the blossoms, champagne metal
petal = 0.075      # width of the petals (0.04 to 0.095)
@pixel(units=5, out="d id")
def form(x, y):
    q = 5 / 6
    best = 9
    for k in range(3):
        j = floor(y / q) + k - 1
        o = 0.5 * (abs(j) % 2)
        i = round(x - o)
        a, b = x - o - i, (y - (j + 0.5) * q) * 1.04
        r, t = hypot(a, b), atan2(b, a) / 6.2832
        f = (fract(t * 6) - 0.5) * 1.0472
        u, v = r * cos(f), r * sin(f)
        pt = hypot(max(abs(u - 0.24) - 0.07, 0), v) - petal * (0.6 + 1.7 * clamp(u - 0.12, 0, 0.24))
        g = (fract(t * 6 + 0.5) - 0.5) * 1.0472
        dr = hypot(r * cos(g) - 0.47, r * sin(g)) - 0.045
        best = min(best, min(min(pt, dr), r - 0.07))
    return best, 1
m    = form()
on   = m.d.smoothstep(0, 0.02)
lip  = (0.06 - m.d).smoothstep(0, 0.06) * on
a    = aniso_noise(scale=(5, 320), octaves=3, gain=0.78, seed=141)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=148)
material(relief=0.025, tile_size=0.2, base=surface(albedo=mix("#b9b1a2", "#e2dac8", (0.45 * a + 0.35 * soft + 0.3 * lip).clamp()), metallic=on.threshold(0.5), roughness=0.3 + 0.14 * a + 0.1 * soft, height=0.85 * m.d.smoothstep(0, 0.05) + 0.1 * lip + 0.02 * a, opacity=on))
