# Cane webbing, 20 cm across: split cane woven upright, level and on both slants, open eight-sided holes
gloss = 0.5        # shine of the cane skin
@pixel(units=8, out="height id skin")
def webbing(x, y):
    best, me, sk = 0, 0, 0
    fx, fy = x - floor(x), y - floor(y)
    for k in range(2):
        a = abs(fx - 0.3 - 0.4 * k)
        if a < 0.095:
            h = 0.5 + 0.12 * cos(6.2832 * (y + 0.5 * k)) + 0.12 * (1 - (a / 0.095) ** 2)
            if h > best:
                best, me, sk = h, 1 + floor(x) + 8 * k, a / 0.095
        b = abs(fy - 0.3 - 0.4 * k)
        if b < 0.095:
            h = 0.5 - 0.12 * cos(6.2832 * (x + 0.5 * k)) + 0.12 * (1 - (b / 0.095) ** 2)
            if h > best:
                best, me, sk = h, 21 + floor(y) + 8 * k, b / 0.095
    p, q = x + y, x - y
    c = abs(p - floor(p + 0.5)) * 0.7071
    if c < 0.1:
        h = 0.42 + 0.1 * (1 - (c / 0.1) ** 2) + 0.08 * cos(6.2832 * q)
        if h > best:
            best, me, sk = h, 41 + floor(p + 0.5) % 8, c / 0.1
    e = abs(q - floor(q + 0.5)) * 0.7071
    if e < 0.1:
        h = 0.42 + 0.1 * (1 - (e / 0.1) ** 2) - 0.08 * cos(6.2832 * p)
        if h > best:
            best, me, sk = h, 61 + (floor(q + 0.5) + 8) % 8, e / 0.1
    return best, me, sk
c    = webbing()
r    = tile_random(c.id, seed=2).value
d    = fine_detail(id=c.id, size=0.03, specks=0.3, pits=0.15, seed=3)
cane = mix("#c39a5c", "#e6cb95", 0.6 * r + 0.4 * d.tint) * (0.6 + 0.7 * d.tone) * (1 - 0.35 * c.skin.pow(3))
hole = c.height.smoothstep(0.25, 0.1)
material(relief=0.018, tile_size=0.2, base=surface(albedo=mix(cane, "#1f1a14", hole), roughness=0.55 - 0.25 * gloss * (1 - hole) + 0.1 * d.tone + 0.3 * hole, height=c.height + 0.01 * d.height, opacity=1 - hole))
