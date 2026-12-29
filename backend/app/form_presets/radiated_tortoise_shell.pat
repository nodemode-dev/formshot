# Radiated tortoise shell, 40 cm across: domed scutes with stepped growth rings and yellow rays bursting from each crown
rays = 0.8         # brightness of the rays
@pixel(units=3, out="height id ray r e")
def dome(x, y):
    yy = y * 4 / 3
    dbest, two, me, ox, oy = 9, 9, 0, 0, 0
    for g in range(9):
        i, j = floor(x) + g % 3 - 1, floor(yy) + floor(g / 3) - 1
        u, v = i % 3, j % 4
        dx, dy = x - i - 0.5 * (j % 2) - 0.12 * (rnd(u, v, 1381) - 0.5), yy - j - 0.5 - 0.12 * (rnd(u, v, 1382) - 0.5)
        d = max(abs(dx) * 0.94, abs(dx) * 0.5 + abs(dy) * 0.84)
        if d < dbest:
            dbest, two, me, ox, oy = d, dbest, 1 + u + 3 * v, dx, dy
        elif d < two:
            two = d
    r = dbest / (dbest + 0.5 * (two - dbest) + 0.001)
    step_ = r * 7 - floor(r * 7)
    th = atan2(oy, ox)
    k = 9
    f = abs((th / 6.2832 + 0.5) * k + 0.4 * rnd(me, 1, 1384) - floor((th / 6.2832 + 0.5) * k + 0.4 * rnd(me, 1, 1384)) - 0.5) * 2
    ray = smoothstep(f, 0.52 + 0.1 * r, 0.4 + 0.1 * r) * smoothstep(r, 0.2, 0.3)
    return 1 - r * 0.75 + 0.05 * smoothstep(step_, 0.0, 0.3) - 0.35 * smoothstep(r, 0.93, 1.0), me, max(ray, smoothstep(r, 0.3, 0.24)), r, two - dbest
s    = dome()
r    = tile_random(s.id, seed=1391).value
grow = 0.5 + 0.5 * sin(s.r * 75)
d    = fine_detail(id=s.id, size=0.03, specks=0.3, pits=0.3, cracks=0.2, seed=1392)
horn = mix("#2d2520", "#4a3a2c", 0.5 * grow + 0.4 * d.tone)
col  = mix(horn, mix("#d6a93e", "#eed58a", 0.5 * grow + 0.4 * r), s.ray * rays) * (0.6 + 0.8 * d.tone)
material(relief=0.1, tile_size=0.4, base=surface(albedo=mix(col, "#6b5a42", s.r.smoothstep(0.94, 1)), roughness=0.34 + 0.18 * d.tint, height=s.height + 0.02 * grow + 0.01 * d.height))
