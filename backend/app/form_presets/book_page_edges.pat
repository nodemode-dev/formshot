# Book fore-edges, stacked, 24 cm across: closed books lying in a pile seen from the page side, hundreds of fine leaves between cloth covers
aged = 0.5         # yellowed pages
depth = 0.5        # depth of the relief
vary = 0.4         # difference in tone from piece to piece
books_ = [(0, 0.17), (0.17, 0.27), (0.27, 0.46), (0.46, 0.55), (0.55, 0.7), (0.7, 0.86), (0.86, 1.0)]
@pixel(units=1, out="page cover id bow")
def pile_(x, y):
    pg, cv, me, bw = 0, 0, 0, 0
    for i, (a, b) in enumerate(books_):
        yy = y + 0.0015 * sin(6.2832 * x + i)
        if yy >= a and yy < b:
            e = min(yy - a, b - yy)
            me = i + 1
            cv = smoothstep(e, 0.0165, 0.0145) * smoothstep(e, 0.0005, 0.002)
            pg = smoothstep(e, 0.0165, 0.0185)
            bw = (yy - a) / (b - a) - 0.5
    return pg, cv, me, bw
p    = pile_()
soft = fbm(freq=6, octaves=6, gain=0.62, seed=676)
fine = fbm(freq=110, octaves=4, gain=0.9, seed=684)
a    = aniso_noise(scale=(4, 420), octaves=2, gain=0.8, seed=695)
b    = aniso_noise(scale=(3, 90), octaves=3, gain=0.7, seed=702)
r    = tile_random(p.id, seed=711).value
clo  = ramp(tile_random(p.id, seed=719).value, [(0, "#7a2a2a"), (0.22, "#2f4a63"), (0.42, "#3f5a40"), (0.6, "#b08a3f"), (0.8, "#4a3a48")], interpolation="constant")
foxs = scatter(count=160, size=0.004, scale=(0.2, 1), outline="natural", seed=730)
tone = 0.4 * a + 0.35 * b + 0.25 * soft
page = mix(mix("#c9c2b2", "#efeade", tone), mix("#a98a58", "#e3cf9f", tone), (aged * (0.1 + 1.7 * r)).clamp())
material(relief=0.02, tile_size=0.24, base=surface(albedo=(mix(mix(mix("#2a211a", page, p.page), clo * (0.8 + 0.4 * fine), p.cover), "#8d6636", foxs.height * p.page * aged * 0.6)) * (1 - 0.4 * vary * tile_random(p.id, seed=737).value),
    roughness=0.88 - 0.1 * p.cover, height=(0.1 + p.page * (0.45 + 0.2 * a + 0.2 * b - 0.6 * p.bow * p.bow) + p.cover * (0.85 + 0.03 * fine)) * (0.4 + 1.2 * depth)))
