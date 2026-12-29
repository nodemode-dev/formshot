# Banded rustication, 3 m across: palace basement in smooth limestone, deep level channels between tall and low courses and hair-fine upright joints
grime = 0.35       # soot and rain streaks
round = 0.4        # how round the edges of the channels are
@pixel(units=8, out="id edge ax ay")
def lay(x, y):
    y = (y + 0.55) % 8
    j = (y > 2.3) + (y > 3.4) + (y > 5.2) + (y > 6.3)
    lo = 2.3 * (y > 2.3) + 1.1 * (y > 3.4) + 1.8 * (y > 5.2) + 1.1 * (y > 6.3)
    hh = 2.3 - 1.2 * (j == 1) - 0.5 * (j == 2) - 1.2 * (j == 3) - 0.6 * (j == 4)
    v = y - lo
    u = (x + 0.6 + 2 * rnd(j, 1, 4)) % 8
    n = 2 + (j % 2)
    i = floor(u / 8 * n)
    a = u - 8 / n * i
    return 1 + i + 3 * j, min(v, hh - v), min(a, 8 / n - a), v
w    = lay()
d    = fine_detail(id=w.id, size=0.04, specks=0.5, pits=0.3, seed=681)
own  = tile_random(w.id, seed=682).value
cut  = w.edge.smoothstep(0.07, 0.09 + 0.22 * round)
fine = w.ax.smoothstep(0.004, 0.02)
deep = 1 - w.edge.smoothstep(0.03, 0.12)
hh   = cut * (0.94 + 0.06 * fine) + 0.05 * own
col  = palette(id=w.id, colors=[(0, "#c2b69e"), (0.5, "#cec3ac"), (1, "#b5a88f")], size=0.2, seed=683) * (0.55 + 0.9 * d.tone) * (0.88 + 0.24 * own)
age  = weather(hh, id=w.id, amount=grime, run_length=0.12, seed=684)
col  = mix(col, col * mix("#ffffff", "#8a8377", 0.7), max(0.65 * age.grime * age.drift, 0.8 * age.runs))
col  = mix(col, "#57503f", 0.55 * deep)
material(relief=0.028, tile_size=3, base=surface(albedo=col, roughness=0.88, height=hh + 0.06 * d.height))
