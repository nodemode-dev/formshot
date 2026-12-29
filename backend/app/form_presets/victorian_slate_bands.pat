# Victorian slate bands, 1.8 m across: fish-scale, pointed and square slates in coloured bands, plum, sea green and grey
lichen = 0.3       # lichen spots
grime = 0.3        # soot
@pixel(units=8, out="h1 id edge down")
def lay(x, y):
    best, me, ed, dn = -9, 0, 0, 0
    r = y * 1.875
    for k in range(3):
        j = floor(r) - k
        jj = (j + 15) % 15
        u = x - 0.5 * (jj % 2)
        i = floor(u)
        ii = (i + 8) % 8
        a = u - i - 0.5 + 0.02 * (rnd(ii, jj, 1) - 0.5)
        f = r - j + 0.04 * (rnd(ii, jj, 2) - 0.5) + 0.02 * (rnd(ii, jj, 3) - 0.5) * a * 4
        band = floor(jj / 3) % 5
        e = min(0.485 - abs(a), 1.95 - f)
        if band == 1 or band == 3:
            e = min(e, 0.485 - hypot(a, max(f - 1.12, 0) * 0.58) * 1.0)
        elif band == 0 :
            e = min(e, (1.95 - f) * 0.58 * 1.2 - abs(a) * 1.1 + 0.03)
        if e > 0:
            h = 0.42 * f + 0.06 * rnd(ii, jj, 5) + 0.05 * smoothstep(e, 0, 0.03)
            if h > best:
                best, me, ed, dn = h, 1 + ii + 8 * jj, smoothstep(e, 0.05, 0.0), f
    return max(best, 0), me, ed, dn
w    = lay()
own  = tile_random(w.id, seed=1471).value
d    = fine_detail(id=w.id, size=0.03, specks=0.3, pits=0.2, seed=1472)
lam  = fbm(freq=14, octaves=7, gain=0.68, seed=1473)
@pixel(units=1, out="b")
def bandof(x, y, id):
    return floor(floor((id - 1) / 8) / 3) % 5
b    = bandof(id=w.id)
wall = ramp(b / 4, [(0, "#5d6a5e"), (0.25, "#5f4a58"), (0.5, "#5b6470"), (0.75, "#76606a"), (1, "#4a525c")], interpolation="constant") * (0.45 + 0.45 * own + 0.7 * d.tone)
wall = mix(wall, "#98a0a4", 0.35 * w.edge)
lich = colonies(size=0.022, amount=0.55 * lichen, levels=3, form="rosette", porosity=0.35, grain=0.005, seed=1475)
wall = mix(wall, mix("#8c927c", "#c2c0a4", lich.interior), 0.85 * lich.mask)
wall = wall * mix("#ffffff", "#948d84", grime * lam.smoothstep(0.4, 0.75))
material(relief=0.022, tile_size=1.8, base=surface(albedo=wall, roughness=0.55 + 0.25 * lam, height=w.h1 + 0.05 * lam + 0.02 * d.height))
