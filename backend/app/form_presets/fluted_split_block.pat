# Split-ribbed block, 1.2 m across: broad ribs with their noses broken off, stepped by half from course to course, smooth grooves, charcoal concrete block
grime = 0.35       # weather
crag = 0.6         # how rough the broken ribs are
@pixel(units=24, out="rib id nose")
def lay(x, y):
    x, y = (x + 0) % 24, (y + 1.7) % 24
    j = floor(y / 4)
    x = (x + 1 * (j % 2) + 0.5) % 24
    i = floor(x / 2)
    f = x / 2 - i
    v = y / 4 - j
    k = floor((x / 8))
    b = min(v, 1 - v) * 4
    c = x % 8
    b = min(b, min(c, 8 - c) + 0.0)
    a = min(f, 1 - f) * 2 + 0.05 * fbm(x, y, 0.5, 0.5, 4)
    return smoothstep(a, 0.16, 0.34) * smoothstep(b, 0.03, 0.09), 1 + k + 3 * j, i + 16 * j + 1
w    = lay()
crag1 = fbm(freq=26, octaves=6, gain=0.66, mode="ridged", seed=971)
g    = aggregate(size=0.009, smallest=0.003, amount=0.7, large=0.4, proud=0.4, seed=972)
d    = fine_detail(size=0.02, specks=0.5, pits=0.4, seed=973)
own  = tile_random(w.id, seed=974).value
top  = w.rib.smoothstep(0.6, 0.95)
chip = ramp(tile_random(g.id, seed=975).value, [(0, "#525355"), (0.5, "#85847f"), (0.85, "#aca89e"), (1, "#c4bdb0")])
base1 = mix("#646567", "#797a7a", own) * (0.5 + d.tone)
wall = mix(base1, mix("#6a6967", chip, 0.7 * g.stone) * (0.5 + 1.0 * crag1), top)
wall = wall * mix("#ffffff", "#a19b8f", fbm(freq=3, octaves=9, gain=0.63, seed=976).levels(0.42, 0.75) * grime)
material(relief=0.04, tile_size=1.2, base=surface(albedo=wall, roughness=0.94, height=0.8 * w.rib + top * (0.15 + 0.45 * crag) * (crag1 - 0.3) + 0.05 * d.height))
