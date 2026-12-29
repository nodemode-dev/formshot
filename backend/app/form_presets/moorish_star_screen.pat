# Moorish star screen, 30 cm across: pierced brass lattice of eight-pointed stars and pointed crosses, soft bevelled bars
bars = 0.085       # width of the bars (0.05 to 0.12)
@pixel(units=3, out="d id")
def form(x, y):
    a, b = abs(x - floor(x) - 0.5), abs(y - floor(y) - 0.5)
    star = min(max(a, b), (a + b) * 0.7071)
    d = bars * 0.5 - abs(star - 0.3536)
    r, t = hypot(a, b), atan2(b, a)
    inner = 0.03 - abs(r - 0.17)
    tie = max(0.02 - min(a, b), 0.02 - abs(a - b) * 0.7071)
    tie = min(tie, min(r - 0.17, 0.3536 - star))
    return max(d, max(inner, tie)), 1 + floor(x) + 3 * floor(y)
m    = form()
on   = m.d.smoothstep(0, 0.02)
lip  = (0.06 - m.d).smoothstep(0, 0.06) * on
a    = aniso_noise(scale=(5, 320), octaves=3, gain=0.78, seed=741)
soft = fbm(freq=5, octaves=7, gain=0.65, seed=748)
tar = (fbm(freq=6, octaves=8, gain=0.68, seed=755) - 0.5).smoothstep(0, 0.25)
material(relief=0.035, tile_size=0.3, base=surface(albedo=mix(mix("#c09a4e", "#f0d694", (0.4 * a + 0.6 * m.d.smoothstep(0, 0.06)).clamp()), "#94713c", tar * 0.6), metallic=on.threshold(0.5), roughness=0.2 + 0.1 * a + 0.2 * tar + 0.05 * soft, height=0.85 * m.d.smoothstep(0, 0.05) + 0.1 * lip + 0.02 * a, opacity=on))
