# Rock-faced ashlar, 2.4 m across: pitched blocks with a chiselled border and a bulging broken face, railway bridge granite
grime = 0.4        # soot and rain
bulge = 0.6        # how far the faces stand out
@pixel(units=8, out="id edge ax ay")
def lay(x, y):
    x, y = (x + 0) % 8, (y + 0.8) % 8
    j = floor(y / 1.6)
    v = y - 1.6 * j
    u = (x + (j % 2) * 1.35) % 8
    i = floor(u / 2.6667)
    a = u - 2.6667 * i
    return 1 + i + 3 * j, min(min(a, 2.6667 - a), min(v, 1.6 - v)) , a, v
w    = lay()
d    = fine_detail(id=w.id, size=0.04, specks=0.5, pits=0.3, seed=711)
own  = tile_random(w.id, seed=712).value
s    = stone_faces(id=w.id, size=0.09, proud=0.2, broken=0.9, ragged=0, layered=0, rough=0.6, cracks=0.2, seed=715)
cut  = w.edge.smoothstep(0.02, 0.045)
boss = w.edge.smoothstep(0.17, 0.2)
stroke = aniso_noise(scale=(110, 24), octaves=3, seed=716)
deep = 1 - w.edge.smoothstep(0.01, 0.05)
hh   = 0.35 * cut + 0.04 * stroke * cut * (1 - boss) + boss * (0.2 + 0.75 * bulge * w.edge.smoothstep(0.15, 0.75) + 0.8 * s.height)
col  = palette(id=w.id, colors=[(0, "#8d8a84"), (0.333, "#a09c94"), (0.667, "#7b7974"), (1, "#a39484")], size=0.2, seed=713) * (0.55 + 0.9 * d.tone) * (0.88 + 0.24 * own)
age  = weather(hh, id=w.id, amount=grime, run_length=0.12, seed=714)
col  = mix(col, col * mix("#ffffff", "#8a8377", 0.7), max(0.65 * age.grime * age.drift, 0.8 * age.runs))
col  = mix(col, "#57503f", 0.55 * deep)
material(relief=0.04, tile_size=2.4, base=surface(albedo=col, roughness=0.88, height=hh + 0.06 * d.height))
