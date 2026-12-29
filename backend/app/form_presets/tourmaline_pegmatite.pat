# Tourmaline pegmatite, 30 cm across: fat black ribbed tourmaline rods in milky quartz with books of pink mica

rods = 0.7         # how many black rods
@pixel(units=5, out="lit id end")
def rod(x, y):
    best, who, en, top = 0, 0, 0, -1
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 10) % 5, (j + 10) % 5
            me = 1 + u + 5 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 547) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 548) - 0.5)
            an = 6.2832 * rnd(u, v, 549)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            l, w, pr = 0.45 + 0.5 * rnd(u, v, 541), 0.05 + 0.12 * rnd(u, v, 542) ** 1.5, rnd(u, v, 543)
            crack = abs(qx * 4 + rnd(u, v, 544) * 7 + 0.4 * noise(x, y, 0.3, 0.3, 545))
            crack = abs(crack - floor(crack) - 0.5)
            if box(qx, qy + 0.01 * fbm(x, y, 0.2, 0.2, 546, 3), l, w) < 0 and pr > top:
                s = qy / w
                best = (0.45 + 0.55 * sqrt(1 - s * s)) * (0.75 + 0.25 * sin(s * 22 + 2 * sin(9 * s))) * smoothstep(crack, 0, 0.05)
                who, en, top = me, 1, pr
    return best, who, en
@pixel(units=9, out="edge id a b")
def book(x, y):
    f1, f2, who, ba, bb = 9, 9, 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 18) % 9, (j + 18) % 9
            me = 1 + u + 9 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 551) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 552) - 0.5)
            an = 6.2832 * rnd(u, v, 553)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            w = hypot(px, py)
            if w < f1:
                f2, f1, who, ba, bb = f1, w, me, qx, qy
            elif w < f2:
                f2 = w
    return f2 - f1, who, ba, bb
r = rod()
k = book()
on = r.end * (rods + 0.05 - tile_random(r.id, seed=553).value).smoothstep(0, 0.01)
d = fine_detail(size=0.02, specks=0.35, pits=0.06, cracks=0.3, seed=554)
noise_ = fbm(freq=20, octaves=3, seed=557)
milk = fbm(freq=4, octaves=7, gain=0.58, seed=555)
is_mica = (tile_random(k.id, seed=556).value < 0.24) * k.edge.smoothstep(0.03, 0.06)
leaf = 0.5 + 0.5 * sin(k.b * 75 + 3 * noise_)
mica = mix("#a77d95", "#d9b9c8", leaf)
quartz = mix("#c9c5bf", "#e9e6e0", milk)
stone = mix(mix(quartz, mica, is_mica), mix("#1f1f20", "#4a4a4c", r.lit), on) * (0.66 + 0.68 * d.tone)
material(relief=0.012, tile_size=0.3, base=surface(albedo=stone, roughness=mix(mix(0.3, 0.2, is_mica), 0.2, on) + 0.12 * d.tone,
    height=0.4 + 0.12 * d.height + 0.05 * is_mica * leaf + on * (0.05 + 0.4 * r.lit)))
