# Art nouveau tile with peacock feathers, 80 cm across: overlapping feather eyes in blue, green and bronze with combed barbs, glossy relief glaze
depth = 0.6        # how dark the glaze pools in the hollows
thin  = 0.35        # how far the crests shine through
shades = ["#1f4a4a", "#2f6d52", "#4f8a5a", "#a87b3a", "#2a8f98", "#23357a"]
marks = [(1, 1, -1.5708, -0.9, 0, 0, 1.3, 0.3, 1.5, 1, 0.006), (1, -1, -1.5708, -0.36, 0, 0.7679, 0.74, 0.045, 1.5, 1, 0.004), (1, -1, -1.5708, -0.36, 0, 0.5934, 0.74, 0.045, 1.5, 2, 0.004), (1, -1, -1.5708, -0.36, 0, 0.4189, 0.74, 0.045, 1.5, 1, 0.004), (1, -1, -1.5708, -0.36, 0, 0.2443, 0.74, 0.045, 1.5, 2, 0.004), (1, -1, -1.5708, -0.36, 0, 0.0873, 0.74, 0.045, 1.5, 1, 0.004), (0, 1, -1.5708, 0.1, 0, 0, 0.23, 0.17, 0, 3, 0.006), (0, 1, -1.5708, 0.07, 0, 0, 0.17, 0.125, 0, 4, 0.005), (0, 1, -1.5708, 0.03, 0, 0, 0.1, 0.085, 0, 5, 0.005), (0, -1, -1.5708, 0.13, 0.03, 0, 0.035, 0.035, 0, 5, 0), (3, 1, -1.5708, -0.5, 0, 0, 0.4, 0.014, 0, 3, 0)]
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
        on = smoothstep(d, -0.005, 0.005)
        col = mix(col, shades[hue], on)
        line = line * (1 - on)
        if rim > 0:
            line = max(line, smoothstep(rim - abs(d), -0.005, 0.005))
        lift = mix(lift, smoothstep(d, 0, 0.045), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.006, 0.026), 1 + i + 4 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=623).value
flow = fbm(freq=12, octaves=6, gain=0.6, seed=329)
d    = fine_detail(id=t.id, size=0.025, specks=0.3, pits=0.3, seed=259)
face = t.height.smoothstep(0.05, 0.4)
form = 0.42 * t.height + 1 * t.lift * 0.5
hollow = (1 - cavity(form, radius=0.012, strength=14)).clamp()
crest = curvature(form, radius=0.006, strength=9).convex.clamp()
glaze = t.kind_color * (1 + 0.25 * (r - 0.5) + 0.8 * (flow - 0.5)) * (0.82 + 0.36 * d.tone)
glaze = mix(glaze, "#14251f", (hollow * depth + 0.7 * t.line).clamp(0, 0.92))
glaze = mix(glaze, "#c9b48e", crest * thin * 0.7)
material(relief=0.012, tile_size=0.8, base=surface(albedo=mix(mix("#6d675c", "#978f81", d.tint), glaze, face),
    roughness=mix(0.9, 0.08 + 0.12 * flow + 0.1 * crest, face), height=form + 0.03 * flow * face + 0.01 * d.height - 0.04 * t.line))
