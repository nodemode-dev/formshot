# Thunder-pattern bronze, 16 cm across: ritual bronze ground of small squared spirals cast in rows, green and blue-grey patina deep in the lines
green = 0.55       # patina in the lines
@pixel(units=5, out="line id")
def form(x, y):
    x, y = (x + 0.4) % 5, (y + 0.4) % 5
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    c = i % 5 + 5 * (j % 5)
    a, b = a * (1 - 2 * (i % 2)), b * (1 - 2 * (j % 2))
    m = max(abs(a), abs(b))
    if a > abs(b):
        t = 0.25 * (b / max(m, 0.001) + 1) / 2
    elif b > abs(a):
        t = 0.25 + 0.25 * (1 - a / max(m, 0.001)) / 2
    elif -a > abs(b):
        t = 0.5 + 0.25 * (1 - b / max(m, 0.001)) / 2
    else:
        t = 0.75 + 0.25 * (a / max(m, 0.001) + 1) / 2
    q = m / 0.125 - t
    f = abs(q - round(q)) * 2
    edge = 0.5 - m
    z = smoothstep(f, 0.62, 0.38)
    if q < 0.3:
        z = 1
    z = max(z, 0) * smoothstep(edge, 0.015, 0.035)
    return z, 1 + c
m    = form()
h    = warp(m.line, amount=0.003, freq=22, octaves=3, seed=584)
d    = fine_detail(size=0.03, specks=0.4, pits=0.4, seed=591)
soft = fbm(freq=5, octaves=9, gain=0.69, seed=598)
gr   = ((1 - h) * 0.45 + soft + 0.15 * d.tone - 0.95 + 0.5 * green).smoothstep(0, 0.12)
grn  = palette(colors=["#5d8a78", "#7fa694", "#4a6e66", "#8fb0a8"], size=0.06, seed=605) * (0.55 + 0.9 * d.tone)
skin = mix("#54402c", "#7d6242", 0.6 * d.tone + 0.4 * soft)
rub  = (h * 0.5 + soft - 0.98).smoothstep(0, 0.1).threshold(0.5)
material(relief=0.035, tile_size=0.16, base=surface(albedo=mix(mix(skin, mix("#a88154", "#cda676", d.tone), rub), grn, gr * (1 - rub)), metallic=rub, roughness=mix(0.5 + 0.14 * d.tone + 0.25 * gr, 0.3 + 0.12 * d.tone, rub), height=h + 0.05 * d.height + 0.06 * gr))
