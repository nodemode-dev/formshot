# Talavera style tile with big hearts, 80 cm across: four tiles join in a wheel of red hearts and green tendrils, yellow border bows, bold brush on cream
brush = 0.85       # how strong the painting is
aged  = 0.2        # fine cracks and pinholes in the glaze
shades = ["#e4dfcf", "#22429a", "#dc9a24", "#2f7d54", "#b5402a", "#5aa0bd"]
marks = [(1, -4, 0, 0.2, 0, 0.2967, 0.5, 0.15, 1.6, 4, 0.007), (1, 4, 0, 0.25, 0, 0, 0.3, 0.05, 1.4, 2, 0.007), (8, -4, 0.7854, 0.52, 0.1, 0, 0.13, 0.016, 1.6, 3, 0), (1, 4, 0.7854, 0.2, 0, 0, 0.38, 0.05, 1, 3, 0.007), (1, -4, 0.7854, 0.68, 0, 0.5236, 0.22, 0.04, 1, 3, 0.007), (0, 4, 0.7854, 0.62, 0, 0, 0.035, 0.035, 0, 2, 0.007), (7, 1, 0, 0, 0, 0, 0.15, 0.02, 0, 1, 0), (4, 1, 0, 0, 0, 0, 0.1, 6, 0.3, 2, 0.007), (2, 4, 0, 1.12, 0, 3.1416, 0.24, 0.035, 1.1868, 1, 0.007), (2, 4, 0, 1.12, 0, 3.1416, 0.15, 0.025, 1.3963, 2, 0), (4, 4, 0.7854, 1.414, 0, 0, 0.22, 8, 0.28, 1, 0.007), (0, 4, 0.7854, 1.414, 0, 0, 0.09, 0.09, 0, 2, 0.007)]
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
    elif kind == 7:
        d = b - abs(r - a)
    elif kind == 8:
        t = (1 - r / a) * c - atan2(v, u) / 6.2831853
        if r < a:
            d = b * (0.5 + 0.5 * r / a) - abs(t - floor(t + 0.5)) * a / c
    return d
@pixel(units=6, out="height id kind_color line lift ink")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    px, py = x - 2 * floor(x / 2 + 0.5), y - 2 * floor(y / 2 + 0.5)
    px, py = px + 0.02 * fbm(x, y, 0.2, 0.2, 455, 3), py + 0.02 * fbm(x, y, 0.2, 0.2, 456, 3)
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
    return smoothstep(e, 0.006, 0.026), 1 + i + 6 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=443).value
load = fbm(freq=24, octaves=6, gain=0.68, seed=325)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.3, cracks=0.35, seed=135)
white = mix("#d4cfc1", "#ebe6d5", 0.4 * r + 0.6 * d.tone)
paint = t.kind_color * (1.35 - 0.75 * load) * (0.9 + 0.2 * r)
art  = mix(white, paint, t.ink * brush * (0.7 + 0.5 * load).clamp(0, 1))
art  = mix(art, "#1a1f38", t.line * brush * (0.55 + 0.6 * load).clamp(0, 1))
art  = mix(art, "#7d6a52", aged * (d.cracks * 0.7 + d.pits * 0.5))
face = t.height.smoothstep(0.05, 0.4)
material(relief=0.004, tile_size=0.8, base=surface(albedo=mix(mix("#8b8375", "#aca393", d.tint), art, face),
    roughness=mix(0.9, 0.12 + 0.1 * load + 0.08 * d.tone + 0.1 * t.line, face), height=0.9 * t.height + 0.05 * d.height + 0.03 * t.ink * load + 0.06 * r * face - 0.03 * t.line))
