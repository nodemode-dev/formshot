# Suminagashi, 40 cm across: thin floating rings of grey and indigo ink, one inside the other, pulled out of shape by a breath of air on soft paper
breath = 0.5       # how far the rings are blown
@pixel(units=2, out="v z")
def rings_(x, y):
    xx = x + breath * (0.3 * noise(x, y, 0.9, 0.9, 2141) + 0.12 * noise(x, y, 0.35, 0.35, 2142))
    yy = y + breath * (0.3 * noise(x, y, 0.9, 0.9, 2143) + 0.12 * noise(x, y, 0.35, 0.35, 2144))
    best, bi = 9, 0
    for m in range(4):
        for n in range(4):
            i, j = floor(xx) + m - 1, floor(yy) + n - 1
            a, b = i % 2, j % 2
            r = hypot(xx - i - 0.2 - 0.6 * rnd(a, b, 2145), yy - j - 0.2 - 0.6 * rnd(a, b, 2146)) / (0.6 + 0.6 * rnd(a, b, 2147))
            if r < best:
                best, bi = r, a + 2 * b
    q = best * 15 + 3 * rnd(bi, 1, 2148)
    k = floor(q)
    w = 0.12 + 0.3 * rnd(k, bi, 2149)
    g = abs(q - k - 0.5)
    return smoothstep(g, w, w - 0.12) * (0.35 + 0.65 * rnd(k, bi, 2150)), rnd(k, bi, 2151) + 0
s    = rings_()
tooth = fbm(freq=50, octaves=5, gain=0.72, seed=2152)
fibre = scratches(count=1200, length=(0.03, 0.12), width=0.0009, angle_spread=360, curve=1, seed=2153)
v    = s.v * (0.75 + 0.5 * tooth)
ink  = ramp(s.z, [(0, "#2a2d34"), (0.45, "#5f646c"), (0.7, "#2c4470"), (0.92, "#a84a3c")], interpolation="constant")
paper = mix("#e6e0d0", "#f0ece0", 0.6 * tooth + 0.5 * fibre)
material(relief=0.0014, tile_size=0.4, base=surface(albedo=mix(paper, ink, v.clamp(0, 0.92)), roughness=0.86, height=0.6 * tooth + 0.35 * fibre))
