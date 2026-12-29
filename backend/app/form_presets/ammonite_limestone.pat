# Ammonite limestone, 80 cm across: ribbed spiral ammonites large and small pressed into golden brown lime

ribs = 30          # ribs on one turn (16 to 44)
gold = 0.4         # iron-gold on the shells
@pixel(units=4, out="high id rib whorl")
def horns(x, y):
    best, who, rb, wh, top = 0, 0, 0, 0, -1
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 8) % 4, (j + 8) % 4
            if rnd(u, v, 257) < 0.85:
                me = 1 + u + 4 * v
                px, py = x - i - 0.5 - 0.9 * (rnd(u, v, 254) - 0.5), y - j - 0.5 - 0.9 * (rnd(u, v, 255) - 0.5)
                an = 6.2832 * rnd(u, v, 256)
                qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                sz = 0.22 + 0.42 * rnd(u, v, 251) ** 2
                r = hypot(qx, qy * (1.08 + 0.25 * rnd(u, v, 252))) + 0.012 * fbm(x, y, 0.2, 0.2, 253, 3)
                th = atan2(qy, qx) / 6.2832 + 0.5
                if r < sz and sz > top:
                    k = log(max(r, 0.002) / sz) / log(0.56) + th
                    c = k - floor(k)
                    edge = sz * pow(0.56, 1 - th)
                    if k > th or r < edge * 1.8:
                        hump = 1 - (2 * c - 1) ** 2
                        best = 0.25 + 0.75 * hump ** 0.6 * (0.45 + 0.55 * r / sz)
                        who, rb, wh, top = me, th * 6.2832 - 0.5 * c, hump, sz
    return best, who, rb, wh
a = horns()
on = (a.id > 0) * 1.0
rib = (0.5 + 0.5 * sin(a.rib * ribs)) * a.whorl.smoothstep(0.1, 0.6)
own = tile_random(a.id, seed=258).value
d = fine_detail(size=0.02, specks=0.5, pits=0.2, seed=259)
mud = palette(colors=[(0, "#9d8460"), (0.45, "#b39a74"), (0.75, "#84704f"), (0.92, "#c2ad89")], size=0.14, seed=260)
shell = mix(mix("#6e5a42", "#a88d68", own), "#b98a45", gold * own) * (0.55 + 0.35 * a.whorl + 0.35 * rib)
stone = mix(mud, shell, on) * (0.6 + 0.8 * d.tone)
material(relief=0.035, tile_size=0.8, base=surface(albedo=stone, roughness=0.68 + 0.15 * d.tone - 0.2 * on * rib, height=0.35 + 0.08 * d.height + on * (0.42 * a.high + 0.14 * rib)))
