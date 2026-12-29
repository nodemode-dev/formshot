# Imbricated shingle, 70 cm across: flat sea-worn discs stacked like roof tiles, all leaning up the beach
@pixel(units=9, out="h id edge band")
def disc(x, y):
    h, id, edge, band = -1, 0, 0, 0
    for j in range(-1, 2):
        for i in range(-1, 2):
            gx, gy = floor(x) + i, floor(y) + j
            a, b = gx % 9, gy % 9
            dx = x - gx - 0.5 - 0.7 * (rnd(a, b, 13) - 0.5)
            dy = y - gy - 0.5 - 0.7 * (rnd(a, b, 14) - 0.5)
            q, w = rnd(a, b, 15), rnd(a, b, 16)
            t = 0.0 + 0.8 * (rnd(a, b, 17) - 0.5)
            u, v = dx * cos(t) + dy * sin(t), dy * cos(t) - dx * sin(t)
            r, me = hypot(u, v), 1 + a + b * 9
            A, B = 0.5 + 0.35 * q, 0.38 + 0.2 * w
            e = hypot(u / A, v / B)
            e += 0.05 * noise(x, y, 0.4, 0.4, 11)
            if e < 1:
                z = 0.5 * rnd(a, b, 12) + 0.8 * v / B * (0.6 + 0.3 * q) + 0.2 * u
                z += 0.28 * sqrt(1 - e ** 3)
                if z > h:
                    h, id, edge, band = z, me, 1 - e, u * (q - 0.5) + v * 0.5
    return h, id, edge, band
s    = disc()
wet  = 0.3         # wet and dark
r, k = tile_random(s.id, seed=21).value, tile_random(s.id, seed=22).value
d    = fine_detail(id=s.id, size=0.03, specks=0.5, pits=0.15, seed=23)
st   = ramp(r, [(0, "#6b7378"), (0.2, "#8b8d8a"), (0.38, "#a39a8c"), (0.52, "#59626a"), (0.66, "#8c7768"), (0.8, "#b9b3a6"), (0.92, "#6d6a72")], interpolation="constant")
lam  = (0.06 - abs(fract(s.band * 4 + k) - 0.5) * 0.5).smoothstep(0, 0.05) * (k - 0.55).smoothstep(0, 0.05)
st   = mix(st * (0.6 + 0.8 * d.tone), "#ddd6c8", lam * 0.7) * (1 - 0.35 * wet)
gap  = (0 - s.h - 0.1).smoothstep(0, 0.3)
material(relief=0.055, tile_size=0.7, base=surface(albedo=mix(st, "#4c463d", gap * 0.8), roughness=0.62 - 0.4 * wet + 0.12 * d.tone, height=0.5 + 0.5 * s.h + 0.02 * d.height))
