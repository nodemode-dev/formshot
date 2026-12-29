# Hexagon-perforated sheet, 10 cm across: honeycomb screen with thin bright webs left between six-sided holes, gold anodised satin
web = 0.08         # width left between the holes (0.04 to 0.15)
@pixel(units=7, out="d id")
def form(x, y):
    q = 7 / 8
    best = 9
    for k in range(3):
        j = floor(y / q) + k - 1
        o = 0.5 * (abs(j) % 2)
        i = round(x - o)
        a, b = abs(x - o - i), abs(y - (j + 0.5) * q)
        best = min(best, max(a, a * 0.5 + b * 0.866 * 0.99))
    return best - (0.5 - web), 1
m    = form()
on   = m.d.smoothstep(0, 0.02)
lip  = (0.06 - m.d).smoothstep(0, 0.06) * on
a    = aniso_noise(scale=(5, 320), octaves=3, gain=0.78, seed=732)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=739)
material(relief=0.03, tile_size=0.1, base=surface(albedo=mix("#8b6f3c", "#e0bd78", (0.45 * a + 0.35 * soft + 0.3 * lip).clamp()), metallic=on.threshold(0.5), roughness=0.26 + 0.14 * a + 0.1 * soft, height=0.85 * m.d.smoothstep(0, 0.05) + 0.1 * lip + 0.02 * a, opacity=on))
