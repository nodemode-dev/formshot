# Cut-pile raffia cloth, 45 cm across: angular interlaced ribbons in dark plush on flat straw-coloured raffia, lines doubled and broken by hand
wear = 0.35        # pile rubbed away
@pixel(units=8, out="band rim id")
def lace_(x, y):
    p, q = x + y + 0.06 * noise(x, y, 2, 2, 901), x - y + 0.06 * noise(x, y, 2, 2, 902)
    i, j = floor(p / 2), floor(q / 2)
    a, b = p / 2 - i - 0.5, q / 2 - j - 0.5
    over = (i + j) % 2
    d = abs(b)
    if over == 0:
        d = abs(a)
    g = d < 0.36
    if d >= 0.36:
        d = abs(a) + abs(b) - d
        g = d < 0.36 and max(abs(a), abs(b)) > 0.41
    ln = smoothstep(abs(d - 0.27), 0.05, 0.03) + smoothstep(abs(d - 0.09), 0.05, 0.03)
    if g == 0:
        m = max(abs(a), abs(b))
        ln = smoothstep(abs(m - 0.44), 0.02, 0.01) * 0
    return min(ln * g, 1), g, 1 + i % 8 + 9 * (j % 8)
p    = lace_()
pl   = pile(count=190, kind="cut", lean=0.3, stray=0.7, clump=0.4, splay=0.4, fibres=8, twist=0.2, uneven=0.7, seed=903)
@pixel(units=96, out="t side")
def raff(x, y):
    i, j = floor(x), floor(y)
    a, b = x - i - 0.5, y - j - 0.5
    if (i + j) % 2 == 0:
        return 1 - 3 * a * a, 0
    return 1 - 3 * b * b, 1
w    = raff()
gx, gy = aniso_noise(scale=(400, 20), octaves=3, gain=0.8, seed=904), aniso_noise(scale=(20, 400), octaves=3, gain=0.8, seed=905)
soft = fbm(freq=6, octaves=6, gain=0.62, seed=906)
fur  = p.band * (1 - soft.smoothstep(0.62, 0.85) * wear)
straw = mix("#a8834c", "#dcbc82", mix(gx, gy, w.side)) * (0.72 + 0.3 * w.t)
mid  = mix("#8a5a2e", "#b07a42", pl.tone)
body = mix(mix(straw, mid, p.rim * 0.55), mix("#251c18", "#5a4030", pl.tone), fur)
material(relief=0.012, tile_size=0.45, base=surface(albedo=body, roughness=0.82 + 0.1 * pl.tone, height=0.15 * w.t + 0.75 * fur * (0.55 + 0.45 * pl.height) + 0.1 * p.rim))
