# Cuenca tile with raised ridges, 60 cm across: pressed seams of clay hold green, ochre and blue glaze, split pomegranates in the corners, sevillian renaissance
pool = 0.5         # how much the glaze thickens in the middle of a field
dry  = 0.75        # how bare the seams are
shades = ["#e0d6bd", "#1c4a8c", "#2a8f7a", "#c98a28", "#7a2f24"]
marks = [(1, 4, 0.7854, 0.1, 0, 0, 0.5, 0.17, 1.2, 1, 0.012), (1, 4, 0.7854, 0.22, 0, 0, 0.3, 0.09, 1.1, 3, 0.01), (0, 4, 0.7854, 0.33, 0, 0, 0.026, 0.026, 0, 4, 0.008), (0, 4, 0.7854, 0.4, 0, 0, 0.026, 0.026, 0, 4, 0.008), (1, -4, 0.7854, 0.08, 0, 0.5934, 0.36, 0.05, 1, 2, 0.01), (1, -4, 0, 0.5, 0, 2.618, 0.24, 0.05, 1, 2, 0.01), (0, 4, 0, 0.5, 0, 0, 0.07, 0.07, 0, 4, 0.01), (9, 1, 0, 0, 0, 0, 0.1, 8, 0.6, 3, 0.01), (1, -4, 0.7854, 0.57, 0, 0.384, 0.14, 0.03, 1, 2, 0.009)]
@helper
def mark(kind, u, v, a, b, c):
    r, d = hypot(u, v), -1
    if kind == 0:
        d = (1 - hypot(u / a, v / b)) * min(a, b)
    elif kind == 1:
        if u > 0 and u < a:
            d = b * sin(3.1416 * (u / a) ** c) - abs(v)
    elif kind == 9:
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
        lift = mix(lift, smoothstep(d, 0, 0.06), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.006, 0.026), 1 + i + 4 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=324).value
flow = fbm(freq=16, octaves=6, gain=0.6, seed=94)
d    = fine_detail(id=t.id, size=0.025, specks=0.35, pits=0.4, seed=368)
face = t.height.smoothstep(0.05, 0.4)
deep = t.lift * pool
glaze = t.kind_color * (1.12 - 0.35 * deep + 0.25 * (r - 0.5) + 0.7 * (flow - 0.5)) * (0.82 + 0.36 * d.tone)
bare = t.line * dry
art  = mix(glaze, "#b89468", bare * (0.7 + 0.3 * d.tone))
material(relief=0.006, tile_size=0.6, base=surface(albedo=mix(mix("#7d7467", "#a59b8b", d.tint), art, face),
    roughness=mix(0.9, mix(0.07 + 0.1 * flow, 0.35, bare), face), height=0.8 * t.height + 0.35 * t.lift * (0.5 + pool) + 0.55 * t.line + 0.04 * flow + 0.02 * d.height))
