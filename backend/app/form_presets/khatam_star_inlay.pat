# Khatam inlay, 6 cm across: Persian micro-mosaic, six-pointed stars of bone, ebony and dyed wood outlined in fine brass
bright= 0.6  # how bright the brass is
worn  = 0.25  # rubbed and dulled
@helper
def hexcell(x, y, N, R):
    """nearest centre of a honeycomb, N across and R rows: way from it, column, row"""
    z = y * R / units
    X = x * N / units
    best, dx, dy, ci, cj = 9, 0, 0, 0, 0
    for m in range(2):
        j = 2 * round((z - m) / 2) + m
        i = round(X - 0.5 * m)
        px, py = X - i - 0.5 * m, (z - j) * 0.866
        if hypot(px, py) < best:
            best, dx, dy, ci, cj = hypot(px, py), px, py, i % N, j % R
    return dx, dy, ci, cj

@pixel(units=6, out="kind id line")
def star(x, y):
    dx, dy, i, j = hexcell(x, y, 5, 6)
    n1, n2, n3 = dx, -0.5 * dx + 0.866 * dy, -0.5 * dx - 0.866 * dy
    t1, t2 = max(n1, max(n2, n3)), max(-n1, max(-n2, -n3))
    s, g = min(t1, t2), max(t1, t2)
    line, kind = 9, 0
    if s < 0.07:
        kind, line = 1, 0.07 - s
    elif s < 0.13:
        kind, line = 2, min(s - 0.07, 0.13 - s)
    elif s < 0.19:
        kind, line = 3, min(s - 0.13, 0.19 - s)
    elif s < 0.24:
        kind, line = 1, min(s - 0.19, 0.24 - s)
    else:
        a, b, c = n1 * 12, n2 * 12, n3 * 12
        k = (floor(a) + floor(b) + floor(c)) % 2
        kind, line = 4 * k, min(s - 0.24, min(abs(a - round(a)), min(abs(b - round(b)), abs(c - round(c)))) / 14)
    line = min(line, 0.5 - g)
    p = floor(atan2(dy, dx) * 3 / 3.14159 + 6)
    return kind, 1 + p + 12 * floor(s * 20) + 200 * (i + 5 * j), line
s    = star()
wire = s.line.smoothstep(0.011, 0.007)
r    = tile_random(s.id, seed=8828).value
d    = fine_detail(size=0.03, specks=0.35, pits=0.3, seed=7598)
stuff = ramp(s.kind / 4, [(0, "#26201d"), (0.2, "#e8dcc0"), (0.45, "#a63a24"), (0.7, "#3f5e3a"), (0.95, "#c89a5a")], interpolation="constant") * (0.7 + 0.25 * r + 0.35 * d.tone)
dull = fbm(freq=5, octaves=6, gain=0.6, seed=4232).smoothstep(0.35, 0.7) * worn
material(relief=0.0008, tile_size=0.06, base=surface(albedo=mix(mix(stuff, "#a09078", dull * 0.4), mix("#a8843f", "#e6c474", bright), wire), roughness=0.18 + 0.35 * dull + 0.08 * d.tone, height=0.5 + 0.12 * wire + 0.05 * r - 0.1 * d.pits, metallic=wire))
