# Persian style night blue tile with gilding, 50 cm across: fine gold leaves, dots and red touches over deep cobalt, eight-lobed medallions, ilkhanid court ware
brush = 0.95       # how strong the painting is
aged  = 0.2        # fine cracks and pinholes in the glaze
shades = ["#1c2f66", "#c9a04c", "#16244f", "#b5432f"]
marks = [(7, 1, 0, 0, 0, 0, 0.43, 0.009, 0, 1, 0), (4, 1, 0, 0, 0, 0.3927, 0.34, 8, 0.2, 1, 0), (4, 1, 0, 0, 0, 0.3927, 0.322, 8, 0.2, 2, 0), (1, -8, 0, 0.08, 0, 0.384, 0.15, 0.02, 1, 1, 0), (1, 8, 0, 0.19, 0, 0, 0.11, 0.02, 1, 1, 0), (0, 8, 0.3927, 0.24, 0, 0, 0.012, 0.012, 0, 3, 0), (0, 16, 0, 0.385, 0, 0, 0.011, 0.011, 0, 1, 0), (9, 1, 0, 0, 0, 0, 0.085, 8, 0.55, 1, 0), (0, 1, 0, 0, 0, 0, 0.025, 0.025, 0, 3, 0), (1, -4, 0.7854, 0.52, 0, 1.0472, 0.12, 0.018, 1, 1, 0), (1, 4, 0.7854, 0.5, 0, 0, 0.13, 0.026, 1, 1, 0), (0, 4, 0.7854, 0.665, 0, 0, 0.018, 0.018, 0, 3, 0)]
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
    elif kind == 9:
        s = 3.1415927 / b
        t = atan2(v, u)
        t = abs(t - 2 * s * floor(t / (2 * s) + 0.5))
        p, q = r * cos(t), r * sin(t)
        ex, ey = a * c * cos(s) - a, a * c * sin(s)
        d = (q * ex - (p - a) * ey) / hypot(ex, ey)
    return d
@pixel(units=2, out="height id kind_color line lift ink")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    px, py = px + 0.006 * fbm(x, y, 0.2, 0.2, 596, 3), py + 0.006 * fbm(x, y, 0.2, 0.2, 597, 3)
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
    return smoothstep(e, 0.006, 0.026), 1 + i + 2 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=438).value
load = fbm(freq=24, octaves=6, gain=0.68, seed=460)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.3, cracks=0.35, seed=818)
white = mix("#1a2c5f", "#1d3069", 0.4 * r + 0.6 * d.tone)
paint = t.kind_color * (1.35 - 0.75 * load) * (0.9 + 0.2 * r)
art  = mix(white, paint, t.ink * brush * (0.7 + 0.5 * load).clamp(0, 1))
art  = mix(art, "#c9a04c", t.line * brush * (0.55 + 0.6 * load).clamp(0, 1))
art  = mix(art, "#7d6a52", aged * (d.cracks * 0.7 + d.pits * 0.5))
face = t.height.smoothstep(0.05, 0.4)
material(relief=0.004, tile_size=0.5, base=surface(albedo=mix(mix("#5c574e", "#80796c", d.tint), art, face),
    roughness=mix(0.9, 0.09 + 0.1 * load + 0.08 * d.tone + 0.1 * t.line, face), height=0.9 * t.height + 0.05 * d.height + 0.03 * t.ink * load + 0.06 * r * face - 0.03 * t.line))
