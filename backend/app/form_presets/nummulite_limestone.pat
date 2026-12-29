# Nummulite limestone, 12 cm across: coin fossils of the old sea cut through: slim lenses with rows of chambers and round spiral faces in buff lime

coins = 0.8        # how many coins lie in it
@pixel(units=6, out="wall id body")
def coin(x, y):
    wl, who, bd, top = 0, 0, 0, -1
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 12) % 6, (j + 12) % 6
            me = 1 + u + 6 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 277) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 278) - 0.5)
            an = 6.2832 * rnd(u, v, 279)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            pr = rnd(u, v, 271)
            l = 0.28 + 0.34 * rnd(u, v, 272)
            w = l * (0.22 + 0.2 * rnd(u, v, 273))
            if rnd(u, v, 274) < 0.3:
                w = l * 0.93
            r = hypot(qx / l, qy / w) + 0.03 * fbm(x, y, 0.2, 0.2, 275, 3)
            if r < 1 and pr > top:
                n1 = 5 + floor(4 * rnd(u, v, 276))
                th = atan2(qy / w, qx / l)
                k = r * n1 + th / 6.2832
                c = k - floor(k)
                turn = floor(k)
                ch = th * (3 + 2 * turn) + 0.6 * c
                cell = abs(ch - floor(ch) - 0.5) * 2
                wl = max(smoothstep(abs(c - 0.5), 0.28, 0.42), 0.8 * smoothstep(cell, 0.72, 0.9))
                wl = max(wl, smoothstep(r, 0.93, 0.97))
                who, bd, top = me, 1, pr
    return wl, who, bd
c = coin()
some = (coins - tile_random(c.id, seed=281).value).smoothstep(0, 0.01) * c.body
own = tile_random(c.id, seed=282).value
d = fine_detail(size=0.02, specks=0.6, pits=0.25, seed=283)
mud = palette(colors=[(0, "#c2ab84"), (0.5, "#b09871"), (0.8, "#d3bf9a")], size=0.09, seed=284)
fill = mix("#8b6f4b", "#a78c66", own)
shell = mix(fill, mix("#e9dfc9", "#d9c9a8", own), c.wall)
stone = mix(mud, shell, some) * (0.6 + 0.8 * d.tone)
material(relief=0.012, tile_size=0.12, base=surface(albedo=stone, roughness=0.7 + 0.12 * d.tone, height=0.5 + 0.1 * d.height + some * (0.28 * c.wall - 0.12)))
