# Kawara roof, 1.8 m across: smoked Japanese roof tiles, shallow wave with a small roll at the side and notched corners, silver-grey carbon sheen
moss = 0.25        # moss in the hollows
sheen = 0.6        # silver sheen of the smoke
@pixel(units=6, out="h1 id lip")
def lay(x, y):
    x, y = (x + 0.45) % 6, (y + 0.4) % 6
    best, me, lip = -9, 0, 0
    for k in range(2):
        v = y * 1.1666667
        j = floor(v) - k
        f = v - j
        u = x + 0.0
        i = floor(u)
        a = u - i
        p = 0.30 + 0.20 * cos(6.2831853 * (a - 0.02)) + 0.22 * smoothstep(abs(a - 0.90), 0.13, 0.0)
        notch = (a > 0.80) * (f > 1.02)
        edge = 1.12 - f
        if edge > 0 and notch < 0.5:
            h = p + 0.24 * f + 0.02 * rnd(i, (j + 7) % 7, 3)
            if h > best:
                best, me, lip = h, 1 + i + 6 * ((j + 7) % 7), smoothstep(edge, 0.05, 0.01)
    return best, me, lip
w    = lay()
own  = tile_random(w.id, seed=1411).value
d    = fine_detail(id=w.id, size=0.03, specks=0.45, pits=0.35, seed=1412)
soft = fbm(freq=5, octaves=9, gain=0.67, seed=1413)
wall = ramp((own + 0.5 * (soft - 0.5)).clamp(), [(0, "#565c63"), (0.25, "#6a7178"), (0.5, "#7b8288"), (0.75, "#4c5157"), (1, "#8a8f93")]) * (0.5 + d.tone)
lich = colonies(size=0.022, amount=0.55 * 0.35, levels=3, form="rosette", porosity=0.35, grain=0.005, seed=1415)
wall = mix(wall, mix("#8c927c", "#c2c0a4", lich.interior), 0.85 * lich.mask)
low  = (0.42 - w.h1).smoothstep(0, 0.2)
grow = (low * 0.25 + soft + 0.5 * fbm(freq=26, octaves=5, gain=0.7, seed=1418) - 1.12 + 0.5 * moss).smoothstep(0, 0.08)
wall = mix(wall, mix("#46531f", "#8a9a45", fbm(freq=110, octaves=4, gain=0.95, seed=1417)), 0.9 * grow)
wall = wall * (1 + 0.25 * w.lip)
material(relief=0.05, tile_size=1.8, base=surface(albedo=wall, roughness=mix(0.72 - 0.42 * sheen * soft.smoothstep(0.3, 0.6), 0.95, max(grow, lich.mask)), height=w.h1 + 0.02 * d.height + 0.05 * grow))
