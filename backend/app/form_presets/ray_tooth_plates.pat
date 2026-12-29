# Ray tooth plates, 8 cm across: a pavement of long locked enamel bars bent like chevrons with small six-sided teeth at the sides, worn smooth
worn = 0.5         # wear of the enamel
@pixel(units=1, out="height id e")
def pave(x, y):
    a = abs(x - 0.5)
    if a < 0.3:
        v = y * 9 + 1.5 * a * a * 9 + 0.06 * noise(x, y, 0.1, 0.1, 2601)
        j = floor(v)
        f = v - j
        return smoothstep(min(min(f, 1 - f) / 9, 0.3 - a), 0.0, 0.014), 1 + j % 9, min(min(f, 1 - f) / 9, 0.3 - a)
    p = (a - 0.3) * 12.5
    c = floor(p)
    v = y * 9 + 0.5 * (c % 2) + 0.05 * noise(x, y, 0.08, 0.08, 2602)
    j = floor(v)
    f, g = v - j, p - c
    e = min(min(f, 1 - f) / 9 + 0.012 * (0.5 - abs(g - 0.5)), min(g, 1 - g) / 12.5 + 0.0)
    return smoothstep(e, 0.0, 0.012), 20 + j % 9 + 9 * c + 60 * (x > 0.5) * (c < 1.5), e

t    = pave()
r    = tile_random(t.id, seed=2611).value
rid  = aniso_noise(scale=(150, 8), octaves=3, gain=0.7, seed=2612)
soft = fbm(freq=5, octaves=5, gain=0.55, seed=2613)
fine = fbm(freq=90, octaves=4, gain=0.8, seed=2614)
crk  = fractures(mode="network", scale=12, width=0.0014, branches=0.6, rough=0.4, seed=2615).depth
enam = ramp(0.45 * r + 0.35 * soft + 0.2 * rid, [(0.15, "#8a6a48"), (0.4, "#c2a274"), (0.65, "#e2d0a8"), (0.9, "#f0e8d2")])
col  = mix("#54402e", mix(enam, "#6b4c32", crk * 0.5) * (0.85 + 0.2 * fine), t.height.smoothstep(0.05, 0.4))
material(relief=0.03, tile_size=0.08, base=surface(albedo=col, roughness=(0.42 - 0.3 * worn * soft.smoothstep(0.35, 0.6) + 0.12 * fine).clamp(0.08, 1), height=0.75 * t.height + 0.08 * r + 0.1 * rid * (1 - 0.7 * worn) - 0.05 * crk))
