# Majolica tile with lemons, 60 cm across: yellow lemons and dark leaves on the branch, turned at random on white glaze, coast of campania
brush = 0.85       # how strong the painting is
aged  = 0.2        # fine cracks and pinholes in the glaze
shades = ["#e6e3d8", "#2f6a42", "#5f9150", "#6b4a2a", "#dcae2c", "#ecd27a"]
marks = [(3, 1, 0, -0.5, 0.02, 0.1047, 1.02, 0.011, 0, 3, 0), (1, 1, 0, -0.35, 0, -0.8727, 0.3, 0.06, 1, 1, 0.007), (1, 1, 0, -0.2, 0.05, 0.9599, 0.3, 0.06, 1, 1, 0.007), (1, 1, 0, 0.12, 0.08, -1.0472, 0.32, 0.062, 1, 1, 0.007), (1, 1, 0, 0.2, 0.1, 0.6981, 0.28, 0.055, 1, 2, 0.007), (1, 1, 0, -0.02, 0.05, 2.0071, 0.27, 0.05, 1, 2, 0.007), (0, 1, 0, -0.1, -0.2, -0.4363, 0.17, 0.12, 0, 4, 0.007), (1, 1, 0, 0.01, -0.24, -0.4363, 0.09, 0.035, 1, 4, 0.007), (0, 1, 0, -0.11, -0.215, -0.4363, 0.08, 0.04, 0, 5, 0), (0, 1, 0, 0.16, 0.27, 0.5236, 0.15, 0.105, 0, 4, 0.007), (1, 1, 0, 0.26, 0.33, 0.5236, 0.08, 0.03, 1, 4, 0.007), (0, 1, 0, 0.15, 0.25, 0.5236, 0.07, 0.035, 0, 5, 0), (4, 1, 0, -0.33, 0.26, 0, 0.085, 5, 0.4, 0, 0.007), (0, 1, 0, -0.33, 0.26, 0, 0.026, 0.026, 0, 4, 0)]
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
    return d
@pixel(units=4, out="height id kind_color line lift ink")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    g = floor(4 * rnd(i, j, 625))
    if g % 2 == 1:
        px, py = py, -px
    if g > 1:
        px, py = -px, -py
    px, py = px + 0.012 * fbm(x, y, 0.2, 0.2, 626, 3), py + 0.012 * fbm(x, y, 0.2, 0.2, 627, 3)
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
r    = tile_random(t.id, seed=269).value
load = fbm(freq=24, octaves=6, gain=0.68, seed=563)
d    = fine_detail(id=t.id, size=0.03, specks=0.4, pits=0.3, cracks=0.35, seed=153)
white = mix("#d6d3c9", "#edeade", 0.4 * r + 0.6 * d.tone)
paint = t.kind_color * (1.35 - 0.75 * load) * (0.9 + 0.2 * r)
art  = mix(white, paint, t.ink * brush * (0.7 + 0.5 * load).clamp(0, 1))
art  = mix(art, "#22301f", t.line * brush * (0.55 + 0.6 * load).clamp(0, 1))
art  = mix(art, "#7d6a52", aged * (d.cracks * 0.7 + d.pits * 0.5))
face = t.height.smoothstep(0.05, 0.4)
material(relief=0.004, tile_size=0.6, base=surface(albedo=mix(mix("#8b8375", "#aca393", d.tint), art, face),
    roughness=mix(0.9, 0.12 + 0.1 * load + 0.08 * d.tone + 0.1 * t.line, face), height=0.9 * t.height + 0.05 * d.height + 0.03 * t.ink * load + 0.06 * r * face - 0.03 * t.line))
