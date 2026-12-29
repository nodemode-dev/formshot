# Fern fossils in shale, 40 cm across: coal age fern fronds printed pale on dark split shale, leaflet by leaflet

prints = 0.7       # how clear the prints are
@pixel(units=3, out="on id vein")
def fern(x, y):
    best, who, vn, top = 0, 0, 0, -1
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 6) % 3, (j + 6) % 3
            me = 1 + u + 3 * v
            px, py = x - i - 0.5 - 0.8 * (rnd(u, v, 1004) - 0.5), y - j - 0.5 - 0.8 * (rnd(u, v, 1005) - 0.5)
            an = 6.2832 * rnd(u, v, 1006)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            l, pr = 0.75 + 0.35 * rnd(u, v, 1001), rnd(u, v, 1002)
            yy = qy - 0.35 * (rnd(u, v, 1003) - 0.5) * qx * qx * 2
            s = (qx + l) / (2 * l)
            if s > 0 and s < 1 and pr > top:
                w = 0.36 * (1 - s) ** 0.8 * smoothstep(s, 0, 0.12) + 0.01
                side = abs(yy)
                q = (qx - 0.55 * side + (0.03 if yy > 0 else 0)) / 0.075
                f = abs(q - floor(q) - 0.5) * 2
                leaf = 1 - side / w
                wide = 0.86 * sqrt(max(leaf, 0)) 
                inn = max(smoothstep(wide - f, 0, 0.12) * (leaf > 0), smoothstep(side, 0.012, 0.006))
                if inn > 0.1:
                    best, who, top = inn, me, pr
                    vn = max(smoothstep(f, 0.16, 0.05), smoothstep(side, 0.016, 0.008))
    return best, who, vn
f = fern()
worn = fbm(freq=10, octaves=7, gain=0.65, seed=1011)
on = f.on * (worn + 0.45 * prints).smoothstep(0.55, 0.68)
own = tile_random(f.id, seed=1012).value
leafy = broken_plates(size=0.28, stretch=1.6, tilt=0, amount=0.4, stray=1, small=0.3, seed=1013)
sheet = tile_random(leafy.id, seed=1014).value
d = fine_detail(size=0.02, specks=0.4, pits=0.1, seed=1015)
shale = mix(mix("#3a3a3b", "#55524e", sheet), "#75593f", 0.5 * worn.smoothstep(0.55, 0.72))
leaf = mix("#b7b1a4", "#c79f6a", own)
stone = mix(shale, leaf * (1 - 0.4 * f.vein), 0.88 * on) * (0.62 + 0.76 * d.tone)
material(relief=0.012, tile_size=0.4, base=surface(albedo=stone, roughness=0.72 + 0.15 * d.tone - 0.2 * on, height=0.4 + 0.3 * leafy.height + 0.08 * d.height + 0.1 * on + 0.06 * f.vein * on))
