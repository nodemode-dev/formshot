# Square cane webbing, 16 cm across: groups of three fine canes crossing at right angles with small square windows between, modern cabinet door
gloss = 0.5        # shine of the cane skin
@pixel(units=6, out="height id skin")
def mesh(x, y):
    fx, fy = x - floor(x), y - floor(y)
    best, me, sk = 0, 0, 0
    for n in range(3):
        a = (fx - 0.29 - 0.21 * n) / 0.092
        b = (fy - 0.29 - 0.21 * n) / 0.092
        if abs(a) < 1:
            z = 0.5 + 0.13 * cos(6.2832 * ((fy - 0.29) / 0.42 + 0.5 * n)) * (1 if fy > 0.18 and fy < 0.82 else 0.4) + 0.12 * sqrt(1 - a * a)
            if z > best:
                best, me, sk = z, 1 + floor(x) + 6 * n, a
        if abs(b) < 1:
            z = 0.5 - 0.13 * cos(6.2832 * ((fx - 0.29) / 0.42 + 0.5 * n)) * (1 if fx > 0.18 and fx < 0.82 else 0.4) + 0.12 * sqrt(1 - b * b)
            if z > best:
                best, me, sk = z, 100 + floor(y) + 6 * n, b
    return best, me, sk
k    = mesh()
r    = tile_random(k.id, seed=861).value
d    = fine_detail(id=k.id, size=0.03, specks=0.3, pits=0.15, seed=862)
hole = k.height.smoothstep(0.1, 0.02)
cane = mix("#c79f63", "#ecd3a0", (0.6 * r + 0.5 * d.tint).clamp()) * (0.5 + 0.8 * d.tone) * (0.4 + 0.6 * k.height.smoothstep(0.1, 0.7))
material(relief=0.008, tile_size=0.16, base=surface(albedo=mix(cane, "#241c15", hole), roughness=mix(0.55 - 0.28 * gloss + 0.15 * d.tone, 0.9, hole), height=k.height + 0.02 * d.height, opacity=1 - hole))
