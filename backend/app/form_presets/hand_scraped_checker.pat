# Hand-scraped surface plate, 30 cm across: cast iron scraped flat in a chequer, short strokes leaning left in one square and right in the next
blue = 0.3         # marking blue left from spotting
@pixel(units=6, out="cut id sq")
def form(x, y):
    x, y = (x + 0.45) % 6, (y + 0.45) % 6
    i, j = floor(x), floor(y)
    s = 1 - 2 * ((i + j) % 2)
    a, b = x - i - 0.5, y - j - 0.5
    u, v = (a + s * b) * 0.7071, (b - s * a) * 0.7071
    c = i % 6 + 6 * (j % 6)
    best, me = 0, 0
    for k in range(9):
        cu, cv = 0.9 * (rnd(c, k, 109) - 0.5), 0.125 * (k - 4) + 0.05 * (rnd(c, k, 116) - 0.5)
        l, w = 0.13 + 0.14 * rnd(c, k, 123), 0.045 + 0.03 * rnd(c, k, 130)
        e = 1 - hypot((u - cu) / l, (v - cv + 0.02 * noise(x, y, 0.1, 0.1, 137)) / w)
        if e > best:
            best, me = e, 1 + k + 9 * c
    return smoothstep(best, 0, 0.3), me, (i + j) % 2
m    = form()
r    = tile_random(m.id, seed=144).value
d    = fine_detail(size=0.02, specks=0.4, pits=0.35, seed=151)
dye  = (fbm(freq=7, octaves=8, gain=0.7, seed=158) - 0.68 + 0.36 * blue).smoothstep(0, 0.12) * (1 - m.cut)
material(relief=0.003, tile_size=0.3, base=surface(albedo=mix(mix(mix("#7f8182", "#9fa1a1", d.tone + 0.3 * m.sq - 0.1), mix("#b9bbbb", "#e2e3e2", r), m.cut), "#6f86c0", dye * 0.8), metallic=1, roughness=mix(0.42 + 0.16 * d.tone, 0.18 + 0.16 * r, m.cut), height=0.8 - 0.4 * m.cut * (0.5 + 0.5 * r) + 0.06 * d.height))
