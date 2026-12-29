# Boa constrictor skin, 35 cm across: wine-brown saddles pinched at the sides on a rosy tan back, oil-slick gloss
gloss = 0.7        # gloss
@pixel(units=44, out="height id a t e u v")
def scales(x, y):
    best, me, aa, tt, ee, uu, vv = 0, 0, 0, 0, 0, 0, 0
    for k in range(2):
        j = floor(y / 1.0) - k
        for g in range(3):
            i = floor(x - 0.5 * (j % 2)) + g - 1
            u, v = i % 44, j % 44
            dx, t = x - i - 0.5 - 0.5 * (j % 2), (y / 1.0 - j) / 1.9
            w = 0.5 * sin(3.14159 * clamp(t, 0, 1)) ** 0.5
            e = w - abs(dx)
            if e > 0 and t < 1:
                z = 0.1 + 0.3 * t + 0.22 * smoothstep(e, 0, 0.2) + 0.0 * smoothstep(abs(dx), 0.12, 0.0) * smoothstep(t, 0, 0.3)
                if z > best:
                    best, me, aa, tt, ee = z, 1 + u + 44 * v, dx / w, t, e
                    uu, vv = (u + 0.5 + 0.5 * (j % 2)) / 44, (v + 0.95) / 44
    return best, me, aa, tt, ee, uu - floor(uu), vv - floor(vv)

s    = scales()
r    = tile_random(s.id, seed=1251).value
@pixel(units=1, out="saddle rim spot")
def pattern(x, y, u=s.u, v=s.v):
    a, f = abs(u - 0.5) * 2, v * 3 - floor(v * 3) - 0.5
    w = 0.13 + 0.2 * smoothstep(a, 0.1, 0.42) - 0.34 * smoothstep(a, 0.5, 0.75) + 0.03 * noise(u, v, 0.1, 0.1, 1252)
    d = abs(f) - w
    q = hypot((a - 0.9) * 0.9, (abs(f) - 0.5) * 0.7)
    return smoothstep(d, 0.02, -0.02), smoothstep(abs(d), 0.05, 0.02), smoothstep(q, 0.17, 0.12)
p    = pattern()
soft = fbm(freq=20, octaves=4, gain=0.6, seed=1253)
col  = mix("#c0a184", "#d9bfa1", soft)
col  = mix(mix(col, "#6e2c1f", p.saddle), "#2c2220", p.rim * 0.85)
col  = mix(col, "#4a3830", p.spot) * (0.8 + 0.3 * r)
col  = mix("#4a3a30", col, s.e.smoothstep(0, 0.12))
film = ramp(fbm(freq=3, octaves=3, gain=0.5, seed=1254), [(0.3, "#e8d0d8"), (0.5, "#d8e6e8"), (0.7, "#ece2c8")])
material(relief=0.008, tile_size=0.35, base=surface(albedo=col * mix("#f0eee8", film, 0.5), roughness=(0.55 - 0.45 * gloss + 0.15 * soft).clamp(0.08, 1), height=s.height))
