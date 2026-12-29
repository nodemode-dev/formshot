# Plaited birch bark, 25 cm across: broad slanting strips of birch bark, pale outside with dark breathing marks, copper brown inside, nordic basket
marks = 0.6        # dark dashes in the bark
@helper
def rule(i, j):
    return (i + j) % 2
@pixel(units=6, out="height id up along across")
def plaits(x, y):
    p, q = x + y + 0.55, x - y + 0.15
    i, j = floor(p), floor(q)
    a, b = p - i - 0.5, q - j - 0.5
    top = rule(i, j)
    wi, wj = 0.95, 0.95
    if top > 0 and abs(a) > wi / 2:
        top = 0
    elif top < 1 and abs(b) > wj / 2:
        top = 1
    real = rule(i, j)
    if top > 0:
        if abs(a) > wi / 2:
            return 0, 0, 0, 0, 0
        ends = 1 - max((1 - rule(i, j - 1)) * smoothstep(b, -0.19999999999999998, -0.5), (1 - rule(i, j + 1)) * smoothstep(b, 0.19999999999999998, 0.5))
        d = a / wi * 2
        z = (0.52 + 0.3 * ends if real > 0 else 0.22) + 0.14 * sqrt(max(1 - d * d, 0))
        return z, 1 + i % 6, 1, q, d
    if abs(b) > wj / 2:
        return 0, 0, 0, 0, 0
    ends = 1 - max(rule(i - 1, j) * smoothstep(a, -0.19999999999999998, -0.5), rule(i + 1, j) * smoothstep(a, 0.19999999999999998, 0.5))
    d = b / wj * 2
    z = (0.52 + 0.3 * ends if real < 1 else 0.22) + 0.14 * sqrt(max(1 - d * d, 0))
    return z, 500 + j % 6, 0, p, d
k    = plaits()
@pixel(units=6, out="fibre split")
def grain(x, y):
    u, v, n = k.along(x, y), k.across(x, y), k.id(x, y)
    f = 0
    for m in range(4):
        q = 3.0 * 2.1 ** m
        e = v * q + 40 * rnd(n, m, 423)
        g = u * 0.5 * (m + 1) + 9 * rnd(n, m, 213)
        c, r = floor(e), floor(g)
        r0, r1 = r % (3 * (m + 1)), (r + 1) % (3 * (m + 1))
        f += mix(mix(rnd(c, r0, 379 + m), rnd(c + 1, r0, 379 + m), smoothstep(e - c, 0, 1)), mix(rnd(c, r1, 379 + m), rnd(c + 1, r1, 379 + m), smoothstep(e - c, 0, 1)), smoothstep(g - r, 0, 1)) / 4
    return f, smoothstep(abs(f - 0.5), 0.02, 0)
g    = grain()
r    = tile_random(k.id, seed=161).value
d    = fine_detail(id=k.id, size=0.03, specks=0.3, pits=0.12, cracks=0.1, seed=880)
warm = mix("#b9794c", "#d9a676", (0.55 * r + 0.75 * g.fibre - 0.15).clamp())
cool = mix("#cfc0a6", "#e6dcc8", (0.55 * r + 0.75 * g.fibre - 0.15).clamp())
leaf = mix(cool, warm, k.up) * (0.55 + 0.75 * d.tone) * (0.35 + 0.65 * k.height.smoothstep(0.12, 0.62))
@pixel(units=6, out="out")
def dashes(x, y):
    u, v, n = k.along(x, y), k.across(x, y), k.id(x, y)
    best = 0
    for m in range(3):
        c = floor(u * 5) + m - 1
        o = c % 30
        w_ = rnd(o, n, 77)
        e = abs(u * 5 - c - rnd(o, n, 78)) / (0.05 + 0.13 * rnd(o, n, 79))
        best = max(best, smoothstep(e, 1, 0.5) * (1 if abs(v - 1.6 * (w_ - 0.5)) < 0.1 + 0.5 * rnd(o, n, 80) else 0))
    return best
leaf = mix(leaf, "#4a3227", dashes() * marks)
material(relief=0.014, tile_size=0.25, base=surface(albedo=mix(leaf, "#2a211a", (k.id == 0) * 0.9), roughness=0.55 + 0.2 * d.tone + 0.1 * g.fibre, height=k.height + 0.05 * g.fibre + 0.015 * d.height))
