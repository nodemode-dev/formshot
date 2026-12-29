# Diamond-point rustication, 2.4 m across: every block cut to a low pyramid, a wall of points that flash light and shade, pink and white marble
grime = 0.3        # soot and rain streaks
point = 0.7        # how high the points stand
@pixel(units=8, out="id edge ax ay")
def lay(x, y):
    x, y = (x + 0) % 8, (y + 0.66) % 8
    j = floor(y / 1.3333)
    v = y - 1.3333 * j
    u = (x + 1 * (j % 2)) % 8
    i = floor(u / 2)
    a = u - 2 * i
    return 1 + i + 4 * j, min(min(a, 2 - a), min(v, 1.3333 - v)), a, v
w    = lay()
d    = fine_detail(id=w.id, size=0.04, specks=0.5, pits=0.3, seed=691)
own  = tile_random(w.id, seed=692).value
cut  = w.edge.smoothstep(0.03, 0.06)
deep = 1 - w.edge.smoothstep(0.01, 0.06)
hh   = 0.3 * cut + 1.5 * (0.3 + 0.7 * point) * (w.edge - 0.09).clamp(0, 1)
col  = palette(id=w.id, colors=[(0, "#c9b8a8"), (0.333, "#d9d0c2"), (0.667, "#c49f92"), (1, "#e0d8ca")], size=0.2, seed=693) * (0.55 + 0.9 * d.tone) * (0.88 + 0.24 * own)
age  = weather(hh, id=w.id, amount=grime, run_length=0.12, seed=694)
col  = mix(col, col * mix("#ffffff", "#8a8377", 0.7), max(0.65 * age.grime * age.drift, 0.8 * age.runs))
col  = mix(col, "#57503f", 0.55 * deep)
material(relief=0.055, tile_size=2.4, base=surface(albedo=col, roughness=0.88, height=hh + 0.06 * d.height))
