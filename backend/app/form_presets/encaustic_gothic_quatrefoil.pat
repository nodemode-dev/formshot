# Encaustic tile with gothic quatrefoils, 75 cm across: pointed quatrefoil windows in black, buff and blue inside a square band, minster floor
worn  = 0.35        # how far feet have paled it
grain = 0.5        # speckle of the body
shades = ["#2b2a2b", "#cdb283", "#3f5a7a", "#a1492f"]
marks = [(5, 1, 0, 0, 0, 0, 0.47, 0.47, 0, 1, 0), (5, 1, 0, 0, 0, 0, 0.435, 0.435, 0, 0, 0), (0, 4, 0, 0.17, 0, 0, 0.185, 0.185, 0, 1, 0), (0, 4, 0, 0.17, 0, 0, 0.15, 0.15, 0, 2, 0), (5, 1, 0, 0, 0, 0.7854, 0.16, 0.16, 0, 1, 0), (5, 1, 0, 0, 0, 0.7854, 0.125, 0.125, 0, 2, 0), (1, 4, 0, 0.02, 0, 0, 0.27, 0.055, 1, 1, 0), (1, 4, 0.7854, 0.02, 0, 0, 0.16, 0.035, 1, 3, 0), (0, 1, 0, 0, 0, 0, 0.032, 0.032, 0, 3, 0), (1, 4, 0.7854, 0.3, 0, 0, 0.24, 0.055, 1, 1, 0), (1, -4, 0.7854, 0.32, 0, 0.8378, 0.13, 0.035, 1, 1, 0)]
@helper
def mark(kind, u, v, a, b, c):
    r, d = hypot(u, v), -1
    if kind == 0:
        d = (1 - hypot(u / a, v / b)) * min(a, b)
    elif kind == 1:
        if u > 0 and u < a:
            d = b * sin(3.1416 * (u / a) ** c) - abs(v)
    elif kind == 5:
        d = 0 - box(u, v, a, b, c)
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
        on = smoothstep(d, -0.005, 0.005)
        col = mix(col, shades[hue], on)
        line = line * (1 - on)
        if rim > 0:
            line = max(line, smoothstep(rim - abs(d), -0.005, 0.005))
        lift = mix(lift, smoothstep(d, 0, 0.05), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.006, 0.022), 1 + i + 3 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=472).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=690)
walk = fbm(freq=4, octaves=8, gain=0.66, seed=236).smoothstep(0.4, 0.68)
body = t.kind_color * (1 + 1.4 * grain * (d.tone - 0.5)) * (0.88 + 0.24 * r)
body = mix(body, "#b5a48c", walk * worn * (0.3 + 0.6 * d.tone))
material(relief=0.0025, tile_size=0.75, base=surface(albedo=mix(mix("#4e463c", "#756b5e", d.tint), body * (1 - 0.35 * d.pits), t.height),
    roughness=mix(0.94, 0.74 - 0.22 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.03 * t.ink * (0.5 + walk)))
