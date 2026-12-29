# Cuban tile with fluted shells, 90 cm across: four fluted shells close to a round rosette over four tiles, coral, sand and ink pigments
worn  = 0.35        # how far feet have paled it
grain = 0.5        # speckle of the body
shades = ["#dbcfb6", "#c4604a", "#2c3640", "#6f9a94"]
marks = [(7, 1, 0, 0, 0, 0, 0.93, 0.05, 0, 2, 0), (1, 20, 0, 0.24, 0, 0, 0.66, 0.085, 1.9, 1, 0), (3, 20, 0, 0.3, 0, 0, 0.5, 0.01, 0, 0, 0), (7, 1, 0, 0, 0, 0, 0.25, 0.03, 0, 2, 0), (4, 1, 0, 0, 0, 0, 0.19, 10, 0.2, 1, 0), (0, 1, 0, 0, 0, 0, 0.07, 0.07, 0, 2, 0), (4, 4, 0.7854, 1.414, 0, 0, 0.36, 4, 0.3, 3, 0), (4, 4, 0.7854, 1.414, 0, 0, 0.22, 4, 0.3, 0, 0), (0, 4, 0.7854, 1.414, 0, 0, 0.08, 0.08, 0, 2, 0)]
@helper
def mark(kind, u, v, a, b, c):
    r, d = hypot(u, v), -1
    if kind == 0:
        d = (1 - hypot(u / a, v / b)) * min(a, b)
    elif kind == 1:
        if u > 0 and u < a:
            d = b * sin(3.1416 * (u / a) ** c) - abs(v)
    elif kind == 3:
        if u > 0 and u < a:
            d = b * (1 - c * u / a) - abs(v)
    elif kind == 4:
        d = a * (1 - c + c * abs(cos(atan2(v, u) * b / 2)) ** 0.7) - r
    elif kind == 7:
        d = b - abs(r - a)
    return d
@pixel(units=4, out="height id kind_color line lift ink")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    px, py = x - 2 * floor(x / 2 + 0.5), y - 2 * floor(y / 2 + 0.5)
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
        on = smoothstep(d, -0.009, 0.009)
        col = mix(col, shades[hue], on)
        line = line * (1 - on)
        if rim > 0:
            line = max(line, smoothstep(rim - abs(d), -0.009, 0.009))
        lift = mix(lift, smoothstep(d, 0, 0.05), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.008, 0.028), 1 + i + 4 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=449).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=887)
walk = fbm(freq=4, octaves=8, gain=0.66, seed=581).smoothstep(0.4, 0.68)
body = t.kind_color * (1 + 1.4 * grain * (d.tone - 0.5)) * (0.88 + 0.24 * r)
body = mix(body, "#b5a48c", walk * worn * (0.3 + 0.6 * d.tone))
material(relief=0.0025, tile_size=0.9, base=surface(albedo=mix(mix("#4e463c", "#756b5e", d.tint), body * (1 - 0.35 * d.pits), t.height),
    roughness=mix(0.94, 0.74 - 0.22 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.03 * t.ink * (0.5 + walk)))
