# Raffia weave, 16 cm across: dry papery raffia ribbons in loose plain weave, uneven widths and split fibres, checks of natural, indigo and rust
split = 0.5        # loose split fibres
@helper
def rule(i, j):
    return (i + j) % 2
@pixel(units=28, out="height id up along across")
def plaits(x, y):
    p, q = x, y
    i, j = floor(p), floor(q)
    a, b = p - i - 0.5, q - j - 0.5
    top = rule(i, j)
    wi, wj = (0.72 + 0.26 * rnd(i % 28, 1, 33)), (0.72 + 0.26 * rnd(j % 28, 2, 33))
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
        return z, 1 + i % 28, 1, q, d
    if abs(b) > wj / 2:
        return 0, 0, 0, 0, 0
    ends = 1 - max(rule(i - 1, j) * smoothstep(a, -0.19999999999999998, -0.5), rule(i + 1, j) * smoothstep(a, 0.19999999999999998, 0.5))
    d = b / wj * 2
    z = (0.52 + 0.3 * ends if real < 1 else 0.22) + 0.14 * sqrt(max(1 - d * d, 0))
    return z, 500 + j % 28, 0, p, d
k    = plaits()
@pixel(units=28, out="fibre split")
def grain(x, y):
    u, v, n = k.along(x, y), k.across(x, y), k.id(x, y)
    f = 0
    for m in range(4):
        q = 3.0 * 2.1 ** m
        e = v * q + 40 * rnd(n, m, 267)
        g = u * 0.5 * (m + 1) + 9 * rnd(n, m, 449)
        c, r = floor(e), floor(g)
        r0, r1 = r % (14 * (m + 1)), (r + 1) % (14 * (m + 1))
        f += mix(mix(rnd(c, r0, 567 + m), rnd(c + 1, r0, 567 + m), smoothstep(e - c, 0, 1)), mix(rnd(c, r1, 567 + m), rnd(c + 1, r1, 567 + m), smoothstep(e - c, 0, 1)), smoothstep(g - r, 0, 1)) / 4
    return f, smoothstep(abs(f - 0.5), 0.02, 0)
g    = grain()
r    = tile_random(k.id, seed=245).value
d    = fine_detail(id=k.id, size=0.03, specks=0.3, pits=0.12, cracks=0.1, seed=468)
warm = mix("#c9aa6e", "#ead6a6", (0.55 * r + 0.75 * g.fibre - 0.15).clamp())
cool = mix("#c4a468", "#e6d09c", (0.55 * r + 0.75 * g.fibre - 0.15).clamp())
leaf = mix(cool, warm, k.up) * (0.55 + 0.75 * d.tone) * (0.35 + 0.65 * k.height.smoothstep(0.12, 0.62))
@pixel(units=28, out="a b")
def dyed(x, y):
    n = k.id(x, y)
    m = (n - 1) if n < 400 else (n - 500)
    return 1 if m % 14 > 2 and m % 14 < 7 else 0, 1 if m % 14 == 10 or m % 14 == 11 else 0
c    = dyed()
leaf = mix(mix(leaf, "#4a5f86" * (0.5 + 0.8 * g.fibre), c.a * 0.85), "#b0603a" * (0.5 + 0.8 * g.fibre), c.b * 0.85)
hair = scratches(count=700, length=(0.03, 0.12), width=0.001, angle_spread=180, curve=0.5, seed=835)
leaf = mix(leaf, "#efdfb4", hair * split * 0.7)
material(relief=0.005, tile_size=0.16, base=surface(albedo=mix(leaf, "#2a211a", (k.id == 0) * 0.9), roughness=0.75 + 0.2 * d.tone + 0.1 * g.fibre, height=k.height + 0.05 * g.fibre + 0.015 * d.height))
