# Pancake ice, 6 m across: round ice plates with turned-up white rims jostling in dark grease ice
@pixel(units=6, out="edge id u v")
def cake(x, y):
    X = x + 0.035 * fbm(x, y, 0.4, 0.4, 78, 4)
    Y = y + 0.035 * fbm(x, y, 0.4, 0.4, 79, 4)
    f1, f2, me, uu, vv = 9, 9, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(X) + i, floor(Y) + j
            a, b = gx % 6, gy % 6
            dx = X - gx - 0.5 - 0.42 * (rnd(a, b, 71) - 0.5)
            dy = Y - gy - 0.5 - 0.42 * (rnd(a, b, 72) - 0.5)
            d = hypot(dx, 1.0 * dy)
            if d < f1:
                t = 6.283 * rnd(a, b, 73)
                f2, f1, me = f1, d, 1 + a + b * 6
                uu, vv = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            elif d < f2:
                f2 = d
    return f2 - f1, me, uu, vv
c    = cake()
rime = 0.55        # height of the white rims
r    = tile_random(c.id, seed=72).value
@pixel(units=6, out="inn rim ring")
def plate(x, y):
    rad = 0.5 + 0.1 * rnd(c.id, 1, 74)
    e = min(c.edge * 0.5, rad - hypot(c.u, c.v) * (1 + 0.08 * noise(c.u * 1.5 + 3 * rnd(c.id, 2, 74), c.v * 1.5, 0.5, 0.5, 75)))
    return smoothstep(e, 0.02, 0.035), smoothstep(e, 0.015, 0.04) * smoothstep(e, 0.14, 0.05), 0.5 + 0.5 * cos(e * 60)
p    = plate()
grit = fbm(freq=90, octaves=5, gain=0.95, seed=76)
soft = fbm(freq=7, octaves=7, gain=0.64, seed=77)
slush = fbm(freq=16, octaves=6, gain=0.7, seed=78)
sea  = mix("#23343d", "#5d7684", slush.smoothstep(0.42, 0.68))
top  = mix(mix("#a9bfca", "#dfe7ea", soft.smoothstep(0.3, 0.6)), "#f0f0ee", (p.rim * (0.5 + 0.9 * grit)).clamp())
top  = mix(top, "#8ba6b5", (1 - p.rim) * p.ring * 0.25)
h    = 0.45 + 0.12 * r + 0.42 * rime * p.rim * (0.6 + 0.6 * soft) + 0.04 * grit
material(relief=0.045, tile_size=6, base=surface(albedo=mix(sea, top, p.inn), roughness=mix(0.12 + 0.35 * slush, 0.6 + 0.2 * grit, p.inn), height=mix(0.12 * slush, h, p.inn)))
