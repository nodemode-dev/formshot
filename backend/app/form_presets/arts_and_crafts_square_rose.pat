# Arts and crafts tile with squared roses, 60 cm across: stylised rose of curled squares on straight stems and small leaves, muted red, moss and oatmeal matt glaze
pool = 0.5         # how much the glaze thickens in the middle of a field
dry  = 0.75        # how bare the lines are
shades = ["#cbbd9c", "#5f6b43", "#99483d", "#c9826e"]
marks = [(3, -1, -1.5708, -0.5, 0.16, 0, 0.55, 0.009, 0, 1, 0), (3, 1, -1.5708, -0.5, 0, 0, 0.5, 0.009, 0, 1, 0), (5, 1, -1.5708, 0.14, 0, 0, 0.22, 0.22, 0.09, 2, 0.008), (8, 1, -1.5708, 0.14, 0, 0, 0.19, 0.02, 2.6, 3, 0), (0, 1, -1.5708, 0.14, 0, 0, 0.045, 0.045, 0, 3, 0), (5, -1, -1.5708, 0.02, 0.32, 0, 0.07, 0.07, 0.03, 2, 0.007), (5, -1, -1.5708, 0.02, 0.32, 0, 0.035, 0.035, 0.015, 3, 0), (1, -1, -1.5708, -0.36, 0, 0.8378, 0.21, 0.042, 0.8, 1, 0.005), (1, -1, -1.5708, -0.24, 0.16, 0.6981, 0.17, 0.035, 0.8, 1, 0.005), (5, -1, -1.5708, 0.43, 0.35, 0, 0.03, 0.03, 0, 1, 0)]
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
    elif kind == 8:
        t = (1 - r / a) * c - atan2(v, u) / 6.2831853
        if r < a:
            d = b * (0.5 + 0.5 * r / a) - abs(t - floor(t + 0.5)) * a / c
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
        lift = mix(lift, smoothstep(d, 0, 0.04), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.006, 0.026), 1 + i + 4 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=52).value
flow = fbm(freq=16, octaves=6, gain=0.6, seed=142)
d    = fine_detail(id=t.id, size=0.025, specks=0.35, pits=0.4, seed=288)
face = t.height.smoothstep(0.05, 0.4)
deep = t.lift * pool
glaze = t.kind_color * (1.12 - 0.35 * deep + 0.25 * (r - 0.5) + 0.7 * (flow - 0.5)) * (0.82 + 0.36 * d.tone)
bare = t.line * dry
art  = mix(glaze, "#4b4030", bare * (0.7 + 0.3 * d.tone))
material(relief=0.005, tile_size=0.6, base=surface(albedo=mix(mix("#7d7467", "#a59b8b", d.tint), art, face),
    roughness=mix(0.9, mix(0.4 + 0.1 * flow, 0.8, bare), face), height=0.8 * t.height + 0.2 * t.lift * (0.5 + pool) - 0.12 * t.line + 0.04 * flow + 0.02 * d.height))
