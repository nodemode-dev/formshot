# Ink doodle tangles, 30 cm across: pen patterns in wandering compartments, scales, checks, spirals, ribbons and dots in black fineliner with grey pencil shade
@pixel(units=4, out="d id dx dy")
def cel(x, y):
    near, bx, by, me = 9, 0, 0, 0
    for m in range(3):
        for n in range(3):
            i, j = floor(x) + m - 1, floor(y) + n - 1
            u, v = i % 4, j % 4
            px, py = i + 0.05 + 0.9 * rnd(u, v, 2281) - x, j + 0.05 + 0.9 * rnd(u, v, 2282) - y
            if hypot(px, py) < near:
                near, bx, by, me = hypot(px, py), px, py, 1 + u + 4 * v
    d = 9
    for m in range(5):
        for n in range(5):
            i, j = floor(x) + m - 2, floor(y) + n - 2
            u, v = i % 4, j % 4
            px, py = i + 0.05 + 0.9 * rnd(u, v, 2281) - x, j + 0.05 + 0.9 * rnd(u, v, 2282) - y
            f = hypot(px - bx, py - by)
            if f > 0.0001:
                d = min(d, ((px + bx) * (px - bx) + (py + by) * (py - by)) / (2 * f))
    return d, me, -bx, -by
weight = 0.5       # thickness of the pen line
c    = cel()
@pixel(units=4, out="ink")
def fill(x, y):
    d, k = c.d(x, y), c.id(x, y)
    xx, yy = x + 0.05 * noise(x, y, 0.9, 0.9, 2284), y + 0.05 * noise(x, y, 0.9, 0.9, 2285)
    w = 0.05 + 0.06 * weight
    t = floor(8 * rnd(k, 1, 2286))
    ink = 0
    u, v = xx * 6, yy * 6
    p, q = floor(u), floor(v)
    a, b = u - p - 0.5, v - q - 0.5
    if t == 0:
        r = 9
        for n in range(3):
            j = floor(v) + 1 - n
            f = u + 0.5 * (j % 2)
            z = hypot(f - floor(f) - 0.5, v - j) * 1.0
            if z < 0.72:
                r = z
                ink = max(smoothstep(abs(z - 0.68), w, w * 0.4), smoothstep(abs(z - 0.42), w * 0.7, w * 0.2))
    elif t == 1:
        ink = ((p + q) % 2 == 0) * 1.0
        ink = max(ink * smoothstep(max(abs(a), abs(b)), 0.5, 0.46), smoothstep(hypot(a, b), 0.18, 0.12))
    elif t == 2:
        r, z = hypot(c.dx, c.dy), atan2(c.dy, c.dx) / 6.2832
        s = r * 8 - z
        ink = smoothstep(abs(s - floor(s) - 0.5), 0.1 + w, w)
    elif t == 3:
        s = v * 0.9 + 0.5 * sin(u * 1.6)
        g = s - floor(s) - 0.5
        ink = max(smoothstep(abs(abs(g) - 0.3), w * 1.1, w * 0.5), (abs(g) < 0.28) * smoothstep(abs(u * 2 - floor(u * 2) - 0.5), w * 1.4, w * 0.6))
    elif t == 4:
        ink = max(smoothstep(hypot(a, b), 0.34, 0.29) * smoothstep(hypot(a + 0.1, b + 0.1), 0.08, 0.13), 0)
        ink = max(ink, smoothstep(hypot(0.5 - abs(a), 0.5 - abs(b)), 0.13, 0.08))
    elif t == 5:
        s = (u + v) * 0.6
        g = (u - v) * 0.6
        m = floor(s)
        ink = smoothstep(abs(s - m - 0.5), w, w * 0.5)
        z = g * 2 * (1 - 2 * (m % 2)) + s * 2
        ink = max(ink, smoothstep(abs(z - floor(z) - 0.5), w * 1.3, w * 0.7))
    elif t == 6:
        z = max(abs(a), abs(b))
        ink = max(smoothstep(abs(z - 0.42), w, w * 0.4), smoothstep(abs(z - 0.27), w, w * 0.4))
        ink = max(ink, smoothstep(z, 0.14, 0.1))
    else:
        z, s = hypot(a, b), atan2(b, a)
        ink = max(smoothstep(abs(z - 0.32 - 0.1 * cos(5 * s)), w, w * 0.4), smoothstep(z, 0.11, 0.07))
    ink *= smoothstep(d, 0.045, 0.06)
    return max(ink, smoothstep(d, 0.03, 0.018))
i_   = fill().ink
tooth = fbm(freq=80, octaves=4, gain=0.78, seed=2287)
pen  = (0.2 - c.d).smoothstep(0, 0.19) * (0.55 + 0.7 * (tooth - 0.3))
paper = mix("#e8e4d9", "#f0ede4", tooth)
paper = mix(paper, "#8f8d8c", (pen * 0.55).clamp())
material(relief=.0006, tile_size=0.3, base=surface(albedo=mix(paper, "#232327", i_ * (0.9 + 0.1 * tooth)), roughness=0.85 - 0.18 * i_, height=0.7 * tooth + 0.05 * i_))
