# Crinoid limestone, 15 cm across: sea lily stems: grey discs with a star hole and fine rays, and beaded columns, crowded in dark lime mud

crowd = 0.75       # how many pieces lie in it
@pixel(units=7, out="lit id disc")
def lily(x, y):
    best, who, dc, top = 0, 0, 0, -1
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 14) % 7, (j + 14) % 7
            me = 1 + u + 7 * v
            px, py = x - i - 0.5 - 1 * (rnd(u, v, 238) - 0.5), y - j - 0.5 - 1 * (rnd(u, v, 239) - 0.5)
            an = 6.2832 * rnd(u, v, 240)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            r0 = 0.16 + 0.2 * rnd(u, v, 231)
            pr = rnd(u, v, 232)
            if pr > top:
                if rnd(u, v, 233) < 0.55:
                    r = hypot(qx, qy * (1 + 0.5 * rnd(u, v, 234)))
                    th = atan2(qy, qx)
                    if r < r0:
                        ray = 0.5 + 0.5 * sin(th * 28)
                        hole = r0 * (0.22 + 0.1 * cos(5 * th))
                        best = 0.75 + 0.25 * ray * smoothstep(r, 0.5 * r0, 0.7 * r0)
                        best *= smoothstep(r, hole, hole + 0.03) * (1 - 0.4 * smoothstep(abs(r - 0.5 * r0), 0.02, 0))
                        best *= smoothstep(r0 - r, 0, 0.03)
                        who, dc, top = me, 1, pr
                else:
                    l, w = 0.35 + 0.45 * rnd(u, v, 235), 0.08 + 0.08 * rnd(u, v, 236)
                    qy += 0.25 * qx * qx * (rnd(u, v, 237) - 0.5) * 3
                    if box(qx, qy, l, w) < 0:
                        s = abs(sin(qx * 3.1416 / 0.085))
                        best = (0.35 + 0.65 * smoothstep(s, 0, 0.45)) * (1 - 0.45 * (qy / w) ** 2)
                        who, dc, top = me, 0, pr
    return best, who, dc
c = lily()
some = (crowd - tile_random(c.id, seed=242).value).smoothstep(0, 0.01) * (c.id > 0)
own = tile_random(c.id, seed=243).value
d = fine_detail(size=0.02, specks=0.5, pits=0.15, seed=244)
mud = palette(colors=[(0, "#55514b"), (0.5, "#6a645b"), (0.8, "#47443f")], size=0.1, seed=245)
bone = mix("#a59d90", "#ddd5c6", own) * (0.35 + 0.7 * c.lit)
stone = mix(mud, bone, some) * (0.6 + 0.8 * d.tone)
material(relief=0.02, tile_size=0.15, base=surface(albedo=stone, roughness=0.55 + 0.2 * d.tone - 0.15 * some, height=0.4 + 0.1 * d.height + some * (0.05 + 0.4 * c.lit)))
