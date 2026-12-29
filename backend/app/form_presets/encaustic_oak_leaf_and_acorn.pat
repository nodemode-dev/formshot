# Encaustic tile with oak leaves, 70 cm across: lobed oak leaves and acorns in white slip on slate blue clay, single tiles turned at random
worn  = 0.35        # how far feet have paled it
grain = 0.5        # speckle of the body
shades = ["#3f5264", "#d8cfb9", "#b98a4a"]
marks = [(3, 1, 0, -0.42, 0.3, -0.6632, 0.5, 0.012, 0, 1, 0), (1, 1, 0, -0.38, 0.28, -0.6632, 0.8, 0.13, 0.95, 1, 0), (0, 1, 0, -0.1545, 0.2307, 0, 0.075, 0.075, 0, 1, 0), (0, 1, 0, -0.2777, 0.0731, 0, 0.075, 0.075, 0, 1, 0), (0, 1, 0, -0.0004, 0.1421, 0, 0.085, 0.085, 0, 1, 0), (0, 1, 0, -0.1544, -0.0549, 0, 0.085, 0.085, 0, 1, 0), (0, 1, 0, 0.1229, 0.014, 0, 0.07, 0.07, 0, 1, 0), (0, 1, 0, -0.0003, -0.1436, 0, 0.07, 0.07, 0, 1, 0), (3, 1, 0, -0.36, 0.27, -0.6632, 0.68, 0.008, 0, 0, 0), (3, 1, 0, -0.2539, 0.1815, 0.1745, 0.13, 0.006, 0, 0, 0), (3, 1, 0, -0.2539, 0.1815, -1.501, 0.13, 0.006, 0, 0, 0), (3, 1, 0, -0.1152, 0.0731, 0.1745, 0.13, 0.006, 0, 0, 0), (3, 1, 0, -0.1152, 0.0731, -1.501, 0.13, 0.006, 0, 0, 0), (3, 1, 0, 0.0109, -0.0254, 0.1745, 0.13, 0.006, 0, 0, 0), (3, 1, 0, 0.0109, -0.0254, -1.501, 0.13, 0.006, 0, 0, 0), (0, 1, 0, 0.27, 0.22, 1.0472, 0.1, 0.062, 0, 2, 0), (0, 1, 0, 0.235, 0.165, 1.0472, 0.045, 0.075, 0, 1, 0), (3, 1, 0, 0.215, 0.13, 4.1888, 0.09, 0.009, 0, 1, 0), (0, 1, 0, -0.27, -0.2, 1.0472, 0.1, 0.062, 0, 2, 0), (0, 1, 0, -0.235, -0.145, 1.0472, 0.045, 0.075, 0, 1, 0), (3, 1, 0, -0.215, -0.11, 1.0472, 0.09, 0.009, 0, 1, 0)]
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
    return d
@pixel(units=3, out="height id kind_color line lift ink")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    e = 0.5 - max(abs(px), abs(py))
    g = floor(4 * rnd(i, j, 419))
    if g % 2 == 1:
        px, py = py, -px
    if g > 1:
        px, py = -px, -py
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
        on = smoothstep(d, -0.005, 0.005)
        col = mix(col, shades[hue], on)
        line = line * (1 - on)
        if rim > 0:
            line = max(line, smoothstep(rim - abs(d), -0.005, 0.005))
        lift = mix(lift, smoothstep(d, 0, 0.05), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.006, 0.022), 1 + i + 3 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=446).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=788)
walk = fbm(freq=4, octaves=8, gain=0.66, seed=394).smoothstep(0.4, 0.68)
body = t.kind_color * (1 + 1.4 * grain * (d.tone - 0.5)) * (0.88 + 0.24 * r)
body = mix(body, "#b5a48c", walk * worn * (0.3 + 0.6 * d.tone))
material(relief=0.0025, tile_size=0.7, base=surface(albedo=mix(mix("#4e463c", "#756b5e", d.tint), body * (1 - 0.35 * d.pits), t.height),
    roughness=mix(0.94, 0.74 - 0.22 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.03 * t.ink * (0.5 + walk)))
