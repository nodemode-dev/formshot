# Iznik style tile with long toothed leaves, 70 cm across: sweeping saw-edged leaves turn round blue and red rosettes, turquoise, cobalt and white
brush = 0.85       # how strong the painting is
aged  = 0.2        # fine cracks and pinholes in the glaze
shades = ["#e6e4da", "#1d3f8a", "#2a8f9c", "#b23a24", "#2f7a55"]
marks = [(6, 4, 0, 0.1, 0.13, 0.4887, 0.62, 0.1488, 9, 1, 0.007), (3, 4, 0, 0.1, 0.13, 0.4887, 0.5704, 0.007, 0.8, 0, 0), (6, 4, 0, 0.16, -0.06, -1.0123, 0.5, 0.12, 9, 2, 0.007), (3, 4, 0, 0.16, -0.06, -1.0123, 0.46, 0.007, 0.8, 0, 0), (4, 4, 0.7854, 0.707, 0, 0, 0.2, 10, 0.3, 3, 0.007), (0, 4, 0.7854, 0.707, 0, 0, 0.1, 0.1, 0, 0, 0.007), (0, 4, 0.7854, 0.707, 0, 0, 0.055, 0.055, 0, 1, 0), (4, 4, 0, 0.5, 0, 0, 0.085, 6, 0.35, 0, 0.007), (0, 4, 0, 0.5, 0, 0, 0.035, 0.035, 0, 3, 0), (4, 1, 0, 0, 0, 0, 0.13, 12, 0.25, 1, 0.007), (4, 1, 0, 0, 0, 0, 0.08, 6, 0.4, 0, 0.007), (0, 1, 0, 0, 0, 0, 0.03, 0.03, 0, 3, 0)]
@helper
def mark(kind, u, v, a, b, c):
    r, d = hypot(u, v), -1
    if kind == 0:
        d = (1 - hypot(u / a, v / b)) * min(a, b)
    elif kind == 3:
        if u > 0 and u < a:
            d = b * (1 - c * u / a) - abs(v)
    elif kind == 4:
        d = a * (1 - c + c * abs(cos(atan2(v, u) * b / 2)) ** 0.7) - r
    elif kind == 6:
        if u > 0 and u < a:
            t = u / a * c
            d = b * sin(3.1416 * (u / a) ** 0.8) * (0.72 + 0.4 * (t - floor(t))) - abs(v)
    return d
@pixel(units=3, out="height id kind_color line lift ink")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    px, py = px + 0.014 * fbm(x, y, 0.2, 0.2, 129, 3), py + 0.014 * fbm(x, y, 0.2, 0.2, 130, 3)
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
r    = tile_random(t.id, seed=499).value
load = fbm(freq=24, octaves=6, gain=0.68, seed=301)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.3, cracks=0.35, seed=287)
white = mix("#d6d4cb", "#edebe1", 0.4 * r + 0.6 * d.tone)
paint = t.kind_color * (1.35 - 0.75 * load) * (0.9 + 0.2 * r)
art  = mix(white, paint, t.ink * brush * (0.7 + 0.5 * load).clamp(0, 1))
art  = mix(art, "#1b2540", t.line * brush * (0.55 + 0.6 * load).clamp(0, 1))
art  = mix(art, "#7d6a52", aged * (d.cracks * 0.7 + d.pits * 0.5))
face = t.height.smoothstep(0.05, 0.4)
material(relief=0.004, tile_size=0.7, base=surface(albedo=mix(mix("#8b8375", "#aca393", d.tint), art, face),
    roughness=mix(0.9, 0.12 + 0.1 * load + 0.08 * d.tone + 0.1 * t.line, face), height=0.9 * t.height + 0.05 * d.height + 0.03 * t.ink * load + 0.06 * r * face - 0.03 * t.line))
