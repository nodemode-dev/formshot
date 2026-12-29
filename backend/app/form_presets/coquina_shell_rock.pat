# Coquina, 20 cm across: nothing but broken shells stuck together: ribbed fans and cups lying every way with gaps between

bleach = 0.5       # how bleached the shells are
@pixel(units=9, out="high id rib")
def shell(x, y):
    best, who, rb = 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(3):
        for n in range(3):
            i, j = i0 + m - 1, j0 + n - 1
            u, v = (i + 18) % 9, (j + 18) % 9
            me = 1 + u + 9 * v
            px, py = x - i - 0.5 - 1.0 * (rnd(u, v, 887) - 0.5), y - j - 0.5 - 1.0 * (rnd(u, v, 888) - 0.5)
            an = 6.2832 * rnd(u, v, 889)
            qx, qy = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
            sz = 0.65 + 0.5 * rnd(u, v, 881)
            lift = rnd(u, v, 882)
            hx = qx + 0.45 * sz
            r = hypot(hx, qy * (0.8 + 0.3 * rnd(u, v, 883)))
            th = atan2(qy, hx)
            lim = sz * (0.55 + 0.45 * cos(th * 1.15)) * (1 + 0.25 * noise(x, y, 0.3, 0.3, 884))
            if r < lim and abs(th) < 1.3:
                z = r / sz
                cup = sqrt(max(1 - (2 * r / lim - 1) ** 2, 0))
                rib = 0.5 + 0.5 * sin(th * (22 + 16 * rnd(u, v, 885)))
                gro = 0.5 + 0.5 * sin(z * 40)
                h = 0.25 + 0.5 * lift + 0.22 * cup + 0.06 * rib * smoothstep(z, 0.1, 0.4) + 0.02 * gro
                if rnd(u, v, 886) > 0.75:
                    h = 0.25 + 0.5 * lift - 0.12 * cup + 0.03 * gro
                if h > best:
                    best, who, rb = h, me, 0.6 * rib + 0.4 * gro
    return best, who, rb
s = shell()
own = tile_random(s.id, seed=891).value
on = (s.id > 0) * 1.0
d = fine_detail(size=0.02, specks=0.5, pits=0.35, seed=892)
hue = ramp(own, [(0, "#d6b78c"), (0.25, "#e4d0ad"), (0.5, "#c08f63"), (0.7, "#e9dcc4"), (0.9, "#a9785a")])
hue = mix(hue, "#e9e0cd", 0.6 * bleach)
grit = mix("#a08458", "#c7ab7e", d.tint)
stone = mix(grit * 0.7, hue * (0.75 + 0.35 * s.rib), on) * (0.58 + 0.84 * d.tone)
material(relief=0.07, tile_size=0.2, base=surface(albedo=stone, roughness=0.8 + 0.14 * d.tone, height=mix(0.2 + 0.15 * fbm(freq=30, octaves=5, seed=893), s.high, on) + 0.04 * d.height))
