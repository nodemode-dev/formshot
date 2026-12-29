# Roasted coffee beans, 15 cm across: heaped ovals, crease side and round side up, oily shine, chaff in the creases
oily = 0.5         # oil on the beans
@pixel(units=13, out="height id crease")
def beans(x, y):
    best, me, cr = 0, 0, 0
    i0, j0 = floor(x), floor(y)
    for m in range(5):
        for n in range(5):
            i, j = i0 + m - 2, j0 + n - 2
            u, v = (i + 13) % 13, (j + 13) % 13
            for k in range(2):
                q = 10 * k
                px, py = x - i - rnd(u, v, 1 + q), y - j - rnd(u, v, 2 + q)
                an = 6.2832 * rnd(u, v, 3 + q)
                a, b = px * cos(an) + py * sin(an), py * cos(an) - px * sin(an)
                e = (a / 0.72) ** 2 + (b / 0.5) ** 2
                if e < 1:
                    h = 0.5 * rnd(u, v, 4 + q) + 0.5 * sqrt(1 - e)
                    c = 0
                    if rnd(u, v, 5 + q) > 0.45:
                        c = smoothstep(abs(b + 0.07 * sin(a * 5)), 0.075, 0.02) * smoothstep(abs(a), 0.68, 0.5)
                        h = 0.5 * rnd(u, v, 4 + q) + 0.36 * sqrt(sqrt(1 - e)) - 0.14 * c
                    if h > best:
                        best, me, cr = h, 1 + u + 13 * v + 169 * k, c
    return best, me, cr
b    = beans()
r    = tile_random(b.id, seed=1).value
d    = fine_detail(id=b.id, size=0.02, specks=0.3, pits=0.25, cracks=0.2, seed=2)
col  = ramp(r, [(0, "#2f1a10"), (0.4, "#472a19"), (0.75, "#5f3a22"), (1, "#3a2114")]) * (0.55 + 0.9 * d.tone)
material(relief=0.075, tile_size=0.15, base=surface(albedo=mix(mix(col, "#9a7346", b.crease * 0.45), "#120a06", b.height.smoothstep(0.25, 0.05)), roughness=0.48 - 0.26 * oily + 0.2 * d.tone + 0.2 * b.crease, height=b.height + 0.01 * d.height))
