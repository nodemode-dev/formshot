# Etching, 25 cm across: fine bitten lines crossing at angles, denser in the shade of soft folds, warm black ink with plate tone on cream
bite = 0.5         # depth of the bite
f    = warp(fbm(freq=2, octaves=2, gain=0.35, seed=1921), amount=0.06, freq=3, octaves=1, seed=1922).levels(0.32, 0.68)
@pixel(units=1, out="ink")
def hatch_(x, y):
    t = f(x, y)
    ink = 0
    wx = 0.0035 * noise(x, y, 0.09, 0.09, 1923)
    for k in range(4):
        a, b = 30, 34
        if k == 1:
            a, b = 40, -20
        if k == 2:
            a, b = 4, 48
        if k == 3:
            a, b = 50, 10
        q = (x + wx) * a + (y + wx) * b
        i = floor(q)
        g = abs(q - i - 0.5)
        dn = clamp((0.92 - 0.25 * k - t) * 2.6, 0, 1)
        br = 0.12 * noise(x, y, 0.05, 0.05, 1924 + k) + 0.1 * (rnd(i % 97, k, 1925) - 0.5)
        w = (0.1 + 0.17 * dn) * smoothstep(dn + br, 0.08, 0.3) * (0.7 + 0.6 * bite)
        ink = max(ink, smoothstep(g, w, w - 0.12) * smoothstep(dn + br, 0.05, 0.12))
    return ink
i_   = hatch_().ink
tooth = fbm(freq=70, octaves=4, gain=0.75, seed=1928)
tone = fbm(freq=3, octaves=6, gain=0.6, seed=1929)
paper = mix("#dfd3b8", "#eee5d0", 0.6 * tooth + 0.4 * tone)
paper = mix(paper, "#b8a684", (0.62 - tone).smoothstep(0, 0.3) * 0.4)
fox  = scatter(count=24, size=0.008, scale=(0.2, 1), softness=1, rough=0.8, seed=1930).height
material(relief=0.0012, tile_size=0.25, base=surface(albedo=mix(mix(paper, "#b08a54", fox * 0.4), "#2c2622", i_ * (0.8 + 0.25 * tooth)), roughness=0.84 - 0.1 * i_, height=0.5 + 0.3 * tooth + 0.3 * i_))
