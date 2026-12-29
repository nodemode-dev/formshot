# Gabbro, 20 cm across: long grey feldspar laths lying criss-cross in black pyroxene, a coarse dark stone from deep down

laths_ = 0.75      # how many pale laths there are
bronze = 0.4       # bronze gleam of the black crystals
@pixel(units=10, out="side id along")
def laths(x, y):
    top, dd, who, aa = -1, 1, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 20) % 10, (j + 20) % 10
            me = 1 + u + 10 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 75) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 76) - 0.5)
            an = 6.2832 * rnd(u, v, 77)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            w, l = 0.06 + 0.1 * rnd(u, v, 71), 0.45 + 0.45 * rnd(u, v, 72)
            e = box(qx, qy, l, w) + 0.03 * fbm(x, y, 0.2, 0.2, 73, 3)
            if e < 0 and rnd(u, v, 74) > top:
                top, dd, who, aa = rnd(u, v, 74), qy / w, me, e / w
    return dd, who, aa
@pixel(units=14, out="edge id a b")
def dark(x, y):
    f1, f2, who, ba, bb = 9, 9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 28) % 14, (j + 28) % 14
            me = 1 + u + 14 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 81) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 82) - 0.5)
            an = 6.2832 * rnd(u, v, 83)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            w = hypot(px, py)
            if w < f1:
                f2, f1, who, ba, bb = f1, w, me, qx, qy
            elif w < f2:
                f2 = w
    return f2 - f1, who, ba, bb
l = laths()
g = dark()
d = fine_detail(size=0.012, specks=0.4, pits=0.05, seed=91)
own = tile_random(l.id, seed=92).value
some = (laths_ - tile_random(l.id, seed=93).value).smoothstep(0, 0.01) * (l.along < 0)
twin = (0.5 + 0.5 * sin(l.side * 6.2832 * 2.5)).smoothstep(0.3, 0.7)
grey = mix("#77797a", "#b5b6b2", own) * (0.78 + 0.32 * twin)
cleave = 0.5 + 0.5 * sin(g.a * 90)
black = mix("#1f1f21", "#3b3a39", 0.5 * cleave + 0.5 * tile_random(g.id, seed=94).value)
black = mix(black, "#7c5a3c", bronze * 0.7 * (tile_random(g.id, seed=95).value > 0.7) * cleave)
stone = mix(black, grey, some) * (0.62 + 0.76 * d.tone)
material(relief=0.0006, tile_size=0.2, base=surface(albedo=stone, roughness=0.12 + 0.1 * d.tone + 0.05 * some, height=0.5 + 0.1 * d.height + 0.03 * own))
