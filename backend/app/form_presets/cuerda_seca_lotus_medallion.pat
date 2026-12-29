# Cuerda seca tile with lotus medallions, 90 cm across: pointed lotus in a lobed shield, turquoise, manganese and white on cobalt, matt brown outlines, timurid court
pool = 0.5         # how much the glaze thickens in the middle of a field
dry  = 0.75        # how bare the lines are
shades = ["#d9d2bf", "#1d3f82", "#23878f", "#c8902f", "#613246"]
marks = [(4, 1, 0, 0, 0, 0.3927, 0.455, 8, 0.12, 2, 0.009), (4, 1, 0, 0, 0, 0.3927, 0.4, 8, 0.12, 0, 0.009), (1, 8, 0.3927, 0.16, 0, 0, 0.22, 0.055, 1, 4, 0.009), (1, 8, 0, 0.1, 0, 0, 0.27, 0.06, 1, 3, 0.009), (1, 8, 0, 0.14, 0, 0, 0.17, 0.025, 1, 0, 0.006), (4, 1, 0, 0, 0, 0, 0.13, 8, 0.2, 1, 0.009), (0, 1, 0, 0, 0, 0, 0.05, 0.05, 0, 3, 0.009), (1, -4, 0.7854, 0.5, 0, 0.8727, 0.19, 0.04, 1, 0, 0.009), (1, 4, 0.7854, 0.48, 0, 0, 0.2, 0.045, 1, 2, 0.009), (0, 4, 0.7854, 0.707, 0, 0, 0.045, 0.045, 0, 3, 0.009)]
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
        on = smoothstep(d, -0.006, 0.006)
        col = mix(col, shades[hue], on)
        line = line * (1 - on)
        if rim > 0:
            line = max(line, smoothstep(rim - abs(d), -0.006, 0.006))
        lift = mix(lift, smoothstep(d, 0, 0.04), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.006, 0.026), 1 + i + 3 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=292).value
flow = fbm(freq=16, octaves=6, gain=0.6, seed=718)
d    = fine_detail(id=t.id, size=0.025, specks=0.35, pits=0.4, seed=320)
face = t.height.smoothstep(0.05, 0.4)
deep = t.lift * pool
glaze = t.kind_color * (1.12 - 0.35 * deep + 0.25 * (r - 0.5) + 0.7 * (flow - 0.5)) * (0.82 + 0.36 * d.tone)
bare = t.line * dry
art  = mix(glaze, "#33251f", bare * (0.7 + 0.3 * d.tone))
material(relief=0.005, tile_size=0.9, base=surface(albedo=mix(mix("#7d7467", "#a59b8b", d.tint), art, face),
    roughness=mix(0.9, mix(0.07 + 0.1 * flow, 0.8, bare), face), height=0.8 * t.height + 0.35 * t.lift * (0.5 + pool) - 0.12 * t.line + 0.04 * flow + 0.02 * d.height))
