# Encaustic tile with fleur de lis, 60 cm across: buff lilies let into red clay, a small quatrefoil at every corner, medieval abbey floor made again in victorian days
worn  = 0.35        # how far feet have paled it
grain = 0.5        # speckle of the body
shades = ["#8c3f2a", "#cfae78"]
marks = [(1, 1, -1.5708, -0.16, 0, 0, 0.52, 0.085, 1.15, 1, 0), (2, -1, -1.5708, 0.06, 0.16, 0, 0.1, 0.036, 1.7453, 1, 0), (1, -1, -1.5708, -0.05, 0, 0.6632, 0.22, 0.034, 1, 1, 0), (2, -1, -1.5708, -0.16, 0.12, 3.1416, 0.07, 0.024, 1.3963, 1, 0), (5, 1, -1.5708, -0.06, 0, 0, 0.024, 0.15, 0, 1, 0), (5, 1, -1.5708, -0.06, 0, 0, 0.008, 0.15, 0, 0, 0), (1, 1, -1.5708, -0.33, 0, 0, 0.22, 0.05, 0.9, 1, 0), (4, 4, 0.7854, 0.707, 0, 0.7854, 0.13, 4, 0.4, 1, 0), (0, 4, 0.7854, 0.707, 0, 0, 0.03, 0.03, 0, 0, 0)]
@helper
def mark(kind, u, v, a, b, c):
    r, d = hypot(u, v), -1
    if kind == 0:
        d = (1 - hypot(u / a, v / b)) * min(a, b)
    elif kind == 1:
        if u > 0 and u < a:
            d = b * sin(3.1416 * (u / a) ** c) - abs(v)
    elif kind == 2:
        t = atan2(v, u) / c
        if abs(t) < 1:
            d = b * (1 - t * t * t * t) ** 0.5 - abs(r - a)
    elif kind == 4:
        d = a * (1 - c + c * abs(cos(atan2(v, u) * b / 2)) ** 0.7) - r
    elif kind == 5:
        d = 0 - box(u, v, a, b, c)
    return d
@pixel(units=3, out="height id kind_color line lift ink")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    col, line, lift, ink = shades[0], 0, 0, 0
    r, way = hypot(px, py), atan2(py, px)
    for kind, n, ph, ox, oy, an, a, b, c, hue, rim in marks:
        s = 6.2831853 / abs(n)
        q = way - ph
        q = q - s * floor(q / s + 0.5)
        if n < 0:
            q = abs(q)
        p, w = r * cos(q) - ox, r * sin(q) - oy
        d = mark(kind, p * cos(an) + w * sin(an), w * cos(an) - p * sin(an), a, b, c)
        on = smoothstep(d, -0.005, 0.005)
        col = mix(col, shades[hue], on)
        line = line * (1 - on)
        if rim > 0:
            line = max(line, smoothstep(rim - abs(d), -0.005, 0.005))
        lift = mix(lift, smoothstep(d, 0, 0.05), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.006, 0.022), 1 + i + 3 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=527).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=537)
walk = fbm(freq=4, octaves=8, gain=0.66, seed=355).smoothstep(0.4, 0.68)
body = t.kind_color * (1 + 1.4 * grain * (d.tone - 0.5)) * (0.88 + 0.24 * r)
body = mix(body, "#b5a48c", walk * worn * (0.3 + 0.6 * d.tone))
material(relief=0.0025, tile_size=0.6, base=surface(albedo=mix(mix("#4e463c", "#756b5e", d.tint), body * (1 - 0.35 * d.pits), t.height),
    roughness=mix(0.94, 0.74 - 0.22 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.03 * t.ink * (0.5 + walk)))
