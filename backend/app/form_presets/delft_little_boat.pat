# Delft style tile with a sailing boat, 39 cm across: a small ship under full sail on a few brushed waves, spider corners, blue on white tin glaze
brush = 0.9       # how strong the painting is
aged  = 0.4        # fine cracks and pinholes in the glaze
shades = ["#e5e5df", "#2c4a86", "#8aa2c8"]
marks = [(3, 4, 0.7854, 0.56, 0, 0, 0.15, 0.006, 0, 1, 0), (3, -4, 0.7854, 0.57, 0, 0.5585, 0.1, 0.006, 0, 1, 0), (3, -4, 0.7854, 0.6, 0, 1.0821, 0.08, 0.006, 0, 1, 0), (0, 4, 0.7854, 0.59, 0, 0, 0.022, 0.022, 0, 1, 0), (0, -4, 0.7854, 0.6, 0.055, 0, 0.012, 0.012, 0, 1, 0), (0, 4, 0.7854, 0.54, 0, 0, 0.012, 0.012, 0, 1, 0), (1, 1, 0, -0.17, 0.1, 0, 0.36, 0.06, 1, 1, 0.005), (5, 1, 0, 0.01, 0.07, 0, 0.19, 0.03, 0, 0, 0), (3, 1, -1.5708, -0.1, 0, 0, 0.3, 0.006, 0, 1, 0), (3, 1, -1.5708, -0.09, 0.09, 0, 0.22, 0.005, 0, 1, 0), (1, 1, -1.5708, -0.04, 0.02, 0.1047, 0.2, 0.06, 0.8, 2, 0.006), (1, 1, -1.5708, -0.05, 0.1, 0.1047, 0.15, 0.045, 0.8, 2, 0.006), (1, 1, -1.5708, -0.05, -0.07, -0.1396, 0.19, 0.04, 0.7, 0, 0.006), (1, 1, 0, 0, -0.19, 0.1396, 0.09, 0.02, 1, 1, 0), (3, 1, 0, -0.3, 0.15, 0.0698, 0.2, 0.006, 0.7, 1, 0), (3, 1, 0, -0.02, 0.165, -0.0698, 0.28, 0.007, 0.7, 1, 0), (3, 1, 0, -0.22, 0.2, 0.0349, 0.3, 0.005, 0.7, 2, 0)]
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
    elif kind == 5:
        d = 0 - box(u, v, a, b, c)
    return d
@pixel(units=3, out="height id kind_color line lift ink")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    px, py = px + 0.012 * fbm(x, y, 0.2, 0.2, 819, 3), py + 0.012 * fbm(x, y, 0.2, 0.2, 820, 3)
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
    return smoothstep(e, 0.006, 0.026), 1 + i + 3 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=11).value
load = fbm(freq=24, octaves=6, gain=0.68, seed=213)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.3, cracks=0.35, seed=375)
white = mix("#d5d5cf", "#ecece6", 0.4 * r + 0.6 * d.tone)
paint = t.kind_color * (1.35 - 0.75 * load) * (0.9 + 0.2 * r)
art  = mix(white, paint, t.ink * brush * (0.7 + 0.5 * load).clamp(0, 1))
art  = mix(art, "#1f3566", t.line * brush * (0.55 + 0.6 * load).clamp(0, 1))
art  = mix(art, "#7d6a52", aged * (d.cracks * 0.7 + d.pits * 0.5))
face = t.height.smoothstep(0.05, 0.4)
material(relief=0.004, tile_size=0.39, base=surface(albedo=mix(mix("#8b8375", "#aca393", d.tint), art, face),
    roughness=mix(0.9, 0.12 + 0.1 * load + 0.08 * d.tone + 0.1 * t.line, face), height=0.9 * t.height + 0.05 * d.height + 0.03 * t.ink * load + 0.06 * r * face - 0.03 * t.line))
