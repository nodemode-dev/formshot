# Cuban tile with a rose medallion, 80 cm across: full-blown rose in three reds inside a scalloped cream frame, grey scrolls in the corners, havana hallway
worn  = 0.35        # how far feet have paled it
grain = 0.5        # speckle of the body
shades = ["#7d8a8a", "#ddd2bb", "#2f4a47", "#6f9070", "#8f2f2c", "#c8685a"]
marks = [(4, 1, 0, 0, 0, 0.3927, 0.47, 8, 0.1, 1, 0), (4, 1, 0, 0, 0, 0.3927, 0.43, 8, 0.1, 2, 0), (1, -8, 0, 0.2, 0, 0.2443, 0.22, 0.045, 1, 3, 0), (4, 1, 0, 0, 0, 0, 0.27, 9, 0.14, 4, 0), (4, 1, 0, 0, 0, 0.3491, 0.205, 8, 0.17, 5, 0), (4, 1, 0, 0, 0, 0, 0.145, 7, 0.2, 4, 0), (4, 1, 0, 0, 0, 0.5236, 0.09, 5, 0.25, 5, 0), (0, 1, 0, 0, 0, 0, 0.03, 0.03, 0, 4, 0), (8, -4, 0.7854, 0.6, 0.075, 0, 0.065, 0.013, 1.3, 1, 0), (1, 4, 0.7854, 0.54, 0, 0, 0.18, 0.035, 1, 1, 0)]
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
    elif kind == 8:
        t = (1 - r / a) * c - atan2(v, u) / 6.2831853
        if r < a:
            d = b * (0.5 + 0.5 * r / a) - abs(t - floor(t + 0.5)) * a / c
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
r    = tile_random(t.id, seed=823).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=241)
walk = fbm(freq=4, octaves=8, gain=0.66, seed=875).smoothstep(0.4, 0.68)
body = t.kind_color * (1 + 1.4 * grain * (d.tone - 0.5)) * (0.88 + 0.24 * r)
body = mix(body, "#b5a48c", walk * worn * (0.3 + 0.6 * d.tone))
material(relief=0.0025, tile_size=0.8, base=surface(albedo=mix(mix("#4e463c", "#756b5e", d.tint), body * (1 - 0.35 * d.pits), t.height),
    roughness=mix(0.94, 0.74 - 0.22 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.03 * t.ink * (0.5 + walk)))
