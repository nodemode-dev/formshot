# Struck medals, 20 cm across: rows of bronze medals with a rayed star in a laurel wreath, raised rims, laid on dark red felt
patina_ = 0.45     # brown patina in the ground
@pixel(units=4, out="height id relief_")
def form(x, y):
    x, y = (x + 0.3) % 4, (y + 0.3) % 4
    q = 4 / 4
    j = floor(y)
    o = 0.0
    i = floor(x)
    a, b = x - i - 0.5, y - j - 0.5
    c = i % 4 + 4 * (j % 4)
    an = 0.35 * (rnd(c, 1, 779) - 0.5)
    a, b = a * cos(an) + b * sin(an), b * cos(an) - a * sin(an)
    r, t = hypot(a, b), atan2(b, a) / 6.2832 + 0.25
    if r > 0.455:
        return 0, 0, 0
    z = 0.5 * smoothstep(r, 0.455, 0.445)
    l = 0.3 * smoothstep(abs(r - 0.435), 0.018, 0.01)
    f = abs(fract(t * 5) - 0.5) * 2
    star = 0.085 + 0.095 * f - r
    l = max(l, 0.36 * smoothstep(star, 0, 0.06))
    ray = abs(fract(t * 40) - 0.5) * 2
    l = max(l, 0.13 * smoothstep(ray, 0.35, 0.65) * smoothstep(r, 0.12, 0.16) * smoothstep(r, 0.27, 0.24))
    s = 1 if fract(t) < 0.5 else -1
    w = fract(t * s) * 2
    k = w * 11
    m = k - floor(k) - 0.5
    for sd in range(2):
        g = 2 * sd - 1
        v = r - 0.335 - g * 0.026
        le = 1 - hypot((m * 0.095 + g * v * 0.7) / 0.05, v / 0.036)
        if w > 0.06 and w < 0.95:
            l = max(l, 0.28 * smoothstep(le, 0, 0.6))
    return z + l, 1 + c, l
m    = form()
on   = m.height.threshold(0.2)
r    = tile_random(m.id, seed=786).value
fine = fbm(freq=100, octaves=3, gain=0.9, seed=793)
low  = 1 - m.relief_.smoothstep(0.02, 0.2)
soft = fbm(freq=7, octaves=8, gain=0.67, seed=800)
felt = fbm(freq=100, octaves=5, gain=1.0, seed=807)
pat  = (low * (0.35 + patina_) + 0.3 * (soft - 0.4)).clamp()
material(relief=0.045, tile_size=0.2, base=surface(albedo=mix(mix("#4f1d22", "#7d343a", felt), mix(mix("#c9945c", "#efc796", 0.4 * r + 0.3 * fine + 0.3 * soft), "#8a6040", pat), on), metallic=on, roughness=mix(0.95, 0.22 + 0.1 * fine + 0.25 * pat, on), height=m.height + 0.05 * felt * (1 - on)))
