# Dragon scales, 60 cm across: heavy keeled shields in blackened bronze, chipped rims, embers of red underneath
chips = 0.4        # damage along the rims
@pixel(units=8, out="height id keel edge")
def shield(x, y):
    best, me, kl, ed = 0, 0, 0, 0
    for k in range(4):
        j = floor(y * 1.5) + k - 2
        off = 0.5 * (abs(j) % 2)
        i = floor(x - off)
        dx, dy = x - i - off - 0.5, y - j / 1.5
        me2 = 1 + (i + 8) % 8 + 8 * ((j + 12) % 12)
        t = dy / 1.35
        w = 0.56 * sqrt(max(1 - abs(t) ** 3, 0)) * (1 - 0.35 * smoothstep(t, 0.45, 1))
        e = min(w - abs(dx), (1 - t) * 0.6) - 0.05 * smoothstep(fbm(x, y, 0.35, 0.35, 7), 0.1, 0.7) * smoothstep(t, 0.2, 0.7)
        if e > 0 and t > 0:
            h = 0.2 + 0.5 * t + 0.22 * smoothstep(e, 0, 0.12) + 0.12 * smoothstep(abs(dx), 0.1, 0.0) + 0.05 * rnd(me2, 1, 2)
            if h > best:
                best, me, kl, ed = h, me2, smoothstep(abs(dx), 0.1, 0.0), smoothstep(e, 0.1, 0.0)
    return best, me, kl, ed
s    = shield()
r    = tile_random(s.id, seed=2).value
d    = fine_detail(id=s.id, size=0.03, specks=0.3, pits=0.35, cracks=0.4, seed=3)
grow = aniso_noise(scale=(60, 12), octaves=5, gain=0.7, seed=4)
horn = mix("#2c2723", "#6b5a45", 0.4 * r + 0.3 * grow + 0.4 * s.keel) * (0.55 + 0.9 * d.tone)
rim  = mix(horn, "#a88a5c", s.edge * (0.4 + chips * d.tone))
under = mix("#3b0d08", "#8a2413", fbm(freq=14, octaves=5, seed=5))
material(relief=0.055, tile_size=0.6, base=surface(albedo=mix(under, rim, s.height.smoothstep(0.1, 0.25)), roughness=0.42 + 0.2 * d.tone - 0.1 * s.keel, height=s.height + 0.04 * grow + 0.04 * d.height))
