# Azulejo with painted diamond points, 90 cm across: flat tiles painted as faceted pyramids in four blues with yellow tips, a trick of light and shade from old palaces
brush = 0.85       # how strong the painting is
aged  = 0.2        # fine cracks and pinholes in the glaze
shades = ["#e3e4e0", "#dfe3e6", "#9db4d6", "#5f80b8", "#28478f", "#d3a02f"]
marks = [(9, 1, 0, 0, 0, 0, 0.07, 4, 0.4, 0, 0.005)]
@helper
def mark(kind, u, v, a, b, c):
    r, d = hypot(u, v), -1
    if kind == 9:
        s = 3.1415927 / b
        t = atan2(v, u)
        t = abs(t - 2 * s * floor(t / (2 * s) + 0.5))
        p, q = r * cos(t), r * sin(t)
        ex, ey = a * c * cos(s) - a, a * c * sin(s)
        d = (q * ex - (p - a) * ey) / hypot(ex, ey)
    return d
@pixel(units=4, out="height id kind_color line lift ink")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    px, py = px + 0.008 * fbm(x, y, 0.2, 0.2, 298, 3), py + 0.008 * fbm(x, y, 0.2, 0.2, 299, 3)
    col, line, lift, ink = shades[0], 0, 0, 0
    a, b = abs(px), abs(py)
    if a + b < 0.5:
        k = 1 + (px > 0) + 2 * (py > 0)
        lift, line = 1 - 2 * (a + b), smoothstep(0.008 - min(min(a, b), 0.5 - a - b), 0, 0.006)
    else:
        k = 1 + (px < 0) + 2 * (py < 0)
        lift, line = 2 * (a + b) - 1, smoothstep(0.008 - abs(0.5 - max(a, b)), 0, 0.006)
    if a + b < 0.16 or a + b > 0.84:
        k = 5
    col, ink = shades[k], 1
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
r    = tile_random(t.id, seed=426).value
load = fbm(freq=24, octaves=6, gain=0.68, seed=864)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.3, cracks=0.35, seed=158)
white = mix("#d3d4d0", "#eaebe7", 0.4 * r + 0.6 * d.tone)
paint = t.kind_color * (1.35 - 0.75 * load) * (0.9 + 0.2 * r)
art  = mix(white, paint, t.ink * brush * (0.7 + 0.5 * load).clamp(0, 1))
art  = mix(art, "#1c2f63", t.line * brush * (0.55 + 0.6 * load).clamp(0, 1))
art  = mix(art, "#7d6a52", aged * (d.cracks * 0.7 + d.pits * 0.5))
face = t.height.smoothstep(0.05, 0.4)
material(relief=0.004, tile_size=0.9, base=surface(albedo=mix(mix("#8b8375", "#aca393", d.tint), art, face),
    roughness=mix(0.9, 0.12 + 0.1 * load + 0.08 * d.tone + 0.1 * t.line, face), height=0.9 * t.height + 0.05 * d.height + 0.03 * t.ink * load + 0.06 * r * face - 0.03 * t.line))
