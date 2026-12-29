# Vermiculated rustication, 1.8 m across: blocks carved all over with winding worm tracks inside a smooth border, sooty Portland stone
grime = 0.45       # soot in the tracks
depth = 0.6        # how deep the tracks are cut
@pixel(units=8, out="id edge ax ay")
def lay(x, y):
    x, y = (x + 0) % 8, (y + 1) % 8
    j = floor(y / 2)
    v = y - 2 * j
    u = (x + 2 * (j % 2)) % 8
    i = floor(u / 4)
    a = u - 4 * i
    return 1 + i + 2 * j, min(min(a, 4 - a), min(v, 2 - v)), a, v
w    = lay()
d    = fine_detail(id=w.id, size=0.04, specks=0.5, pits=0.3, seed=701)
own  = tile_random(w.id, seed=702).value
worm = warp(fbm(freq=22, octaves=2, gain=0.3, seed=703), amount=0.02, freq=14, octaves=2, seed=704)
track = (0.055 - abs(worm - 0.5)).smoothstep(-0.012, 0.012)
cut  = w.edge.smoothstep(0.04, 0.10)
field = w.edge.smoothstep(0.30, 0.33)
deep = max(1 - w.edge.smoothstep(0.02, 0.10), 0.8 * field * (1 - track))
hh   = cut * (0.7 + 0.12 * field) - (0.25 + 0.4 * depth) * field * (1 - track)
col  = palette(id=w.id, colors=[(0, "#b8b1a1"), (0.5, "#c8c2b3"), (1, "#a49c8b")], size=0.2, seed=703) * (0.55 + 0.9 * d.tone) * (0.88 + 0.24 * own)
age  = weather(hh, id=w.id, amount=grime, run_length=0.12, seed=704)
col  = mix(col, col * mix("#ffffff", "#8a8377", 0.7), max(0.65 * age.grime * age.drift, 0.8 * age.runs))
col  = mix(col, "#57503f", 0.55 * deep)
material(relief=0.03, tile_size=1.8, base=surface(albedo=col, roughness=0.88, height=hh + 0.06 * d.height))
