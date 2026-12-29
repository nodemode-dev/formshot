# Azulejo carpet pattern, 1.1 m across: four tiles make one great leafy wheel in blue and yellow on white, seventeenth century church lining
brush = 0.85       # how strong the painting is
aged  = 0.2        # fine cracks and pinholes in the glaze
shades = ["#e3e4e0", "#24458f", "#7f9ccb", "#d3a02f"]
marks = [(7, 1, 0, 0, 0, 0, 0.8, 0.03, 0, 1, 0), (7, 1, 0, 0, 0, 0, 0.8, 0.012, 0, 3, 0), (1, -8, 0, 0.3, 0, 0.3491, 0.42, 0.07, 1, 2, 0.007), (1, 8, 0, 0.28, 0, 0, 0.47, 0.075, 1, 1, 0.007), (1, 8, 0, 0.36, 0, 0, 0.28, 0.03, 1, 0, 0), (1, 8, 0.3927, 0.42, 0, 0, 0.3, 0.06, 1, 3, 0.007), (7, 1, 0, 0, 0, 0, 0.26, 0.025, 0, 1, 0), (4, 1, 0, 0, 0, 0, 0.2, 8, 0.3, 3, 0.007), (0, 1, 0, 0, 0, 0, 0.08, 0.08, 0, 1, 0.007), (1, -4, 0.7854, 0.92, 0, 0.6981, 0.3, 0.07, 1, 1, 0.007), (4, 4, 0.7854, 1.414, 0, 0, 0.34, 8, 0.25, 1, 0.007), (4, 4, 0.7854, 1.414, 0, 0, 0.22, 8, 0.3, 3, 0.007), (0, 4, 0.7854, 1.414, 0, 0, 0.08, 0.08, 0, 0, 0.007)]
@helper
def mark(kind, u, v, a, b, c):
    r, d = hypot(u, v), -1
    if kind == 0:
        d = (1 - hypot(u / a, v / b)) * min(a, b)
    elif kind == 1:
        if u > 0 and u < a:
            d = b * sin(3.1416 * (u / a) ** c) - abs(v)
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
    px, py = px + 0.02 * fbm(x, y, 0.2, 0.2, 682, 3), py + 0.02 * fbm(x, y, 0.2, 0.2, 683, 3)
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
        on = smoothstep(d, -0.006, 0.006)
        col = mix(col, shades[hue], on)
        line = line * (1 - on)
        if rim > 0:
            line = max(line, smoothstep(rim - abs(d), -0.006, 0.006))
        lift = mix(lift, smoothstep(d, 0, 0.05), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.006, 0.026), 1 + i + 4 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=499).value
load = fbm(freq=24, octaves=6, gain=0.68, seed=125)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.3, cracks=0.35, seed=463)
white = mix("#d3d4d0", "#eaebe7", 0.4 * r + 0.6 * d.tone)
paint = t.kind_color * (1.35 - 0.75 * load) * (0.9 + 0.2 * r)
art  = mix(white, paint, t.ink * brush * (0.7 + 0.5 * load).clamp(0, 1))
art  = mix(art, "#1c2f63", t.line * brush * (0.55 + 0.6 * load).clamp(0, 1))
art  = mix(art, "#7d6a52", aged * (d.cracks * 0.7 + d.pits * 0.5))
face = t.height.smoothstep(0.05, 0.4)
material(relief=0.004, tile_size=1.1, base=surface(albedo=mix(mix("#8b8375", "#aca393", d.tint), art, face),
    roughness=mix(0.9, 0.12 + 0.1 * load + 0.08 * d.tone + 0.1 * t.line, face), height=0.9 * t.height + 0.05 * d.height + 0.03 * t.ink * load + 0.06 * r * face - 0.03 * t.line))
