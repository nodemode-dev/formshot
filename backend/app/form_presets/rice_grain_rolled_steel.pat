# Rice-grain rolled stainless, 6 cm across: patterned stainless for lifts and bars, short raised grains lying in pairs, turned at right angles
proud = 0.6        # height of the grains
@pixel(units=8, out="height id")
def form(x, y):
    best, me = 0, 0
    a, b = (x + y), (x - y)
    i, j = floor(a), floor(b)
    u, v = a - i - 0.5, b - j - 0.5
    if (i + j) % 2 > 0.5:
        u, v = v, u
    for k in range(2):
        c = 0.23 * (2 * k - 1)
        e = 1 - hypot(u / 0.44, (v - c) / 0.17)
        if e > best:
            best, me = e, 1 + k + 2 * (i % 8 + 8 * (j % 8))
    return 1 - (1 - best) ** 2, me
m    = form()
r    = tile_random(m.id, seed=631).value
hair = aniso_noise(scale=(4, 420), octaves=3, gain=0.8, seed=638)
print_ = fbm(freq=6, octaves=8, gain=0.68, seed=645).smoothstep(0.5, 0.7)
smears = 0.4       # finger marks
material(relief=0.022, tile_size=0.06, base=surface(albedo=mix("#a8acaf", "#e6e8e9", 0.4 * hair + 0.4 * m.height + 0.2 * r), metallic=1, roughness=0.14 + 0.16 * hair * (1 - m.height) + 0.16 * print_ * smears, height=proud * m.height + 0.01 * hair))
