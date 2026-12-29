# Limestone pavement, 5 m across: bare rounded slabs called clints cut apart by deep grikes, rain pans and runnels on top, green in the gaps
@pixel(units=4, out="edge id u v")
def clint(x, y):
    X = x + 0.07 * fbm(x, y, 0.35, 0.35, 198, 4)
    Y = y + 0.07 * fbm(x, y, 0.35, 0.35, 199, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 4, gy % 4
            dx = X - gx - 0.5 - 0.75 * (rnd(a, b, 191) - 0.5)
            dy = Y - gy - 0.5 - 0.75 * (rnd(a, b, 192) - 0.5)
            d = hypot(dx, 1.7 * dy)
            if d < f1:
                t = 0.0 * rnd(a, b, 193)
                f2, f1, me = f1, d, 1 + a + b * 4
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
green = 0.5        # plants in the grikes
t    = clint()
r    = tile_random(t.id, seed=192).value
run  = warp(fbm(freq=7, octaves=3, gain=0.45, mode="ridged", seed=194), amount=0.06, freq=5, octaves=3, seed=195).smoothstep(0.78, 0.97)
pan  = fbm(freq=9, octaves=4, gain=0.5, seed=196).smoothstep(0.6, 0.68)
crk  = fractures(mode="network", scale=8, width=0.005, wiggle=0.35, branches=0.4, seed=197).depth
d    = fine_detail(id=t.id, size=0.03, specks=0.3, pits=0.5, cracks=0.3, seed=198)
face = t.edge.smoothstep(0.07, 0.12)
dome = t.edge.smoothstep(0.06, 0.4).pow(0.5)
soft = fbm(freq=6, octaves=8, gain=0.68, seed=199)
st   = palette(id=t.id, colors=[(0, "#a3a49f"), (0.5, "#b9b8b0"), (0.85, "#c9c6bb"), (1, "#8d908e")], size=0.16, seed=200) * (0.52 + 0.95 * d.tone)
st   = mix(st, "#6d7069", max(max(run * 0.5, pan * 0.6), (soft - 0.58).smoothstep(0, 0.1) * 0.5))
leaf = plants(density=(1 - face) * green * 1.6, habit="rosette", count=700, size=0.035, leaf=0.01, fullness=0.6, seed=201)
dark = mix("#3c3f2c", "#5d6a35", soft.smoothstep(0.4, 0.6) * green)
gr   = mix(dark, mix("#4f6d2c", "#86a04c", leaf.tip), leaf.leaf)
h    = mix(0.05 + 0.25 * leaf.height, 0.3 + 0.5 * dome + 0.2 * r - 0.14 * run - 0.1 * pan - 0.2 * crk + 0.05 * d.height, face)
material(relief=0.09, tile_size=5, base=surface(albedo=mix(gr, mix(st, "#4b4c47", crk * 0.7), face), roughness=0.88, height=h))
