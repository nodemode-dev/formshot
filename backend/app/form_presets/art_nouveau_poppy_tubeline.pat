# Art nouveau tubelined tile with poppies, 70 cm across: piped clay lines hold red and orange glaze, seed heads and bending buds on dove grey
pool = 0.5         # how much the glaze thickens in the middle of a field
dry  = 0.75        # how bare the seams are
shades = ["#9fa7a3", "#4f6a3a", "#5d7d45", "#b53a22", "#d3692e", "#2c2a28"]
marks = [(3, 1, -1.5708, -0.5, 0, 0, 0.5, 0.012, 0, 1, 0.008), (2, 1, -1.5708, -0.5, 0.3, 4.7124, 0.3, 0.012, 1.4835, 1, 0.008), (2, 1, -1.5708, -0.36, -0.26, 1.5708, 0.26, 0.012, 1.4835, 1, 0.008), (6, -1, -1.5708, -0.46, 0, 0.8727, 0.36, 0.07, 5, 2, 0.009), (0, -1, -1.5708, 0.16, 0.13, 0, 0.17, 0.15, 0, 3, 0.009), (0, 1, -1.5708, 0.24, 0, 0, 0.15, 0.13, 0, 4, 0.009), (0, 1, -1.5708, 0.1, 0, 0, 0.1, 0.17, 0, 3, 0.009), (0, 1, -1.5708, 0.1, 0, 0, 0.05, 0.05, 0, 5, 0.008), (0, 12, 0, 0, 0, 0, 0.001, 0.001, 0, 5, 0), (1, 1, -1.5708, -0.24, 0.31, 0, 0.16, 0.05, 1, 2, 0.009), (1, 1, -1.5708, -0.12, -0.27, 0, 0.16, 0.05, 1, 3, 0.009)]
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
    elif kind == 3:
        if u > 0 and u < a:
            d = b * (1 - c * u / a) - abs(v)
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
r    = tile_random(t.id, seed=169).value
flow = fbm(freq=16, octaves=6, gain=0.6, seed=847)
d    = fine_detail(id=t.id, size=0.025, specks=0.35, pits=0.4, seed=733)
face = t.height.smoothstep(0.05, 0.4)
deep = t.lift * pool
glaze = t.kind_color * (1.12 - 0.35 * deep + 0.25 * (r - 0.5) + 0.7 * (flow - 0.5)) * (0.82 + 0.36 * d.tone)
bare = t.line * dry
art  = mix(glaze, "#2f2a25", bare * (0.7 + 0.3 * d.tone))
material(relief=0.006, tile_size=0.7, base=surface(albedo=mix(mix("#7d7467", "#a59b8b", d.tint), art, face),
    roughness=mix(0.9, mix(0.07 + 0.1 * flow, 0.35, bare), face), height=0.8 * t.height + 0.2 * t.lift * (0.5 + pool) + 0.55 * t.line + 0.04 * flow + 0.02 * d.height))
