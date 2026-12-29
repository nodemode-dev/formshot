# Damascene gold inlay, 10 cm across: blackened steel beaten with gold and silver wire, twelve-pointed stars in rings, dotted borders
lost = 0.25        # gold that has fallen out
@pixel(units=3, out="gold silver")
def form(x, y):
    a, b = x - floor(x) - 0.5, y - floor(y) - 0.5
    r, t = hypot(a, b), atan2(b, a) / 6.2832
    g, s = 0, 0
    f = abs(fract(t * 12) - 0.5) * 2
    star = 0.11 + 0.2 * f
    g = max(g, smoothstep(abs(r - star), 0.014, 0.007))
    g = max(g, smoothstep(star - 0.035 - r, 0, 0.008) * smoothstep(r, 0.065, 0.073) * (abs(fract(r * 40) - 0.5) < 0.33))
    s = max(s, smoothstep(r, 0.045, 0.038))
    for q in (0.345, 0.43):
        g = max(g, smoothstep(abs(r - q), 0.009, 0.004))
    n = t * 36
    d = hypot((n - floor(n) - 0.5) * r * 6.2832 / 36, r - 0.387)
    s = max(s, smoothstep(d, 0.021, 0.015))
    p, q2 = 0.5 - abs(a), 0.5 - abs(b)
    c, w = hypot(p, q2), atan2(q2, p) / 1.5708
    lobes = 0.15 + 0.045 * cos(6.2832 * w * 2)
    if r > 0.45:
        g = max(g, smoothstep(abs(c - lobes), 0.01, 0.005))
        g = max(g, smoothstep(c, lobes - 0.045, lobes - 0.052) * smoothstep(c, 0.05, 0.058) * (abs(fract(w * 10) - 0.5) < 0.3))
        s = max(s, smoothstep(c, 0.032, 0.026))
    return g, s
m    = form()
gone = (fbm(freq=24, octaves=6, gain=0.72, seed=246) - 0.8 + 0.4 * lost).smoothstep(0, 0.02)
g    = (m.gold * (1 - gone)).threshold(0.5)
s    = (m.silver * (1 - gone)).threshold(0.5) * (1 - g)
d    = fine_detail(size=0.02, specks=0.3, pits=0.3, seed=253)
beat = fbm(freq=60, octaves=4, gain=0.8, seed=260)
black = mix("#26262a", "#403f43", d.tone)
material(relief=0.004, tile_size=0.1, base=surface(albedo=mix(mix(black, mix("#e0ac4c", "#f6d88c", beat), g), mix("#c9c8c3", "#ecebe6", beat), s), metallic=max(g, s), roughness=mix(0.4 + 0.16 * d.tone, 0.2 + 0.14 * beat, max(g, s)), height=0.4 + 0.3 * max(g, s) + 0.08 * beat * max(g, s) + 0.1 * d.height - 0.1 * gone * m.gold))
