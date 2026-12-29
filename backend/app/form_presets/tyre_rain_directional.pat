# Rain tyre tread, 30 cm across: sleek arrow grooves sweeping from two straight channels, fine sipes, clean dark rubber
worn = 0.2         # wear
depth = 0.5        # depth of the relief
@pixel(units=6, out="height sipe")
def tread(x, y):
    a = abs(x - 3)
    v = y + 0.28 * a * a * 0.6 + 0.35 * a
    j = floor(v)
    f = v - j - 0.5
    w = 0.12 + 0.05 * a
    g = abs(f + 0.5 - 0.0) if f < 0 else abs(f - 0.5)
    e = g - w * 0.5 * smoothstep(a, 0.35, 0.6)
    e = min(e, abs(a - 0.95) - 0.13)
    e = min(e, max(a - 2.88, 0) * -1 + 0.4 if a > 2.88 else 9)
    if a > 2.93:
        e = -1
    if a < 0.42:
        e = min(abs(a - 0.95) - 0.13, 9)
        n = v * 1.0
        c = abs(fract(y * 1.0) - 0.5)
        e = min(e, max(0.12 - abs(a - 0.42), 0) * -1 + c * 0.6 + 0.02)
    s = 0
    for q in (-0.2, 0.0, 0.2):
        s = max(s, smoothstep(abs(f - q), 0.024, 0.012) * smoothstep(abs(a - 1.95), 0.62, 0.52))
    return smoothstep(e, 0.0, 0.05), s
p    = tread()
d    = fine_detail(size=0.02, specks=0.25, pits=0.2, seed=405)
rub  = aniso_noise(scale=(180, 5), octaves=3, gain=0.7, seed=412)
material(relief=0.03, tile_size=0.3, base=surface(albedo=mix("#232425", "#454749", 0.45 * p.height + 0.25 * d.tone + 0.3 * rub * p.height),
    roughness=0.55 + 0.2 * d.tone - 0.15 * worn * rub, height=((1 - 0.35 * worn) * 0.9 * p.height - 0.35 * p.sipe * p.height + 0.02 * rub + 0.015 * d.height) * (0.4 + 1.2 * depth)))
