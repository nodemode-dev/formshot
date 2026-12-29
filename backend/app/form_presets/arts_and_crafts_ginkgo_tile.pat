# Arts and crafts tile with ginkgo leaves, 70 cm across: fan-shaped ginkgo leaves carved in slices, matt ochre and grey green, tiles set at random turns
depth = 0.6        # how dark the glaze pools in the hollows
thin  = 0.3        # how far the crests shine through
shades = ["#8b9484", "#c0903a", "#d3ac5c"]
marks = [(1, 1, 0, -0.16, 0.12, -2.7227, 0.2963, 0.0756, 2.2, 1, 0.004), (1, 1, 0, -0.16, 0.12, -2.3213, 0.3282, 0.0756, 2.2, 1, 0.004), (1, 1, 0, -0.16, 0.12, -1.9199, 0.36, 0.0756, 2.2, 1, 0.004), (1, 1, 0, -0.16, 0.12, -1.5184, 0.3282, 0.0756, 2.2, 1, 0.004), (1, 1, 0, -0.16, 0.12, -1.117, 0.2963, 0.0756, 2.2, 1, 0.004), (3, 1, 0, -0.16, 0.12, 1.2217, 0.198, 0.009, 0, 1, 0), (1, 1, 0, 0.12, 0.22, -1.3265, 0.2798, 0.0714, 2.2, 2, 0.004), (1, 1, 0, 0.12, 0.22, -0.925, 0.3099, 0.0714, 2.2, 2, 0.004), (1, 1, 0, 0.12, 0.22, -0.5236, 0.34, 0.0714, 2.2, 2, 0.004), (1, 1, 0, 0.12, 0.22, -0.1222, 0.3099, 0.0714, 2.2, 2, 0.004), (1, 1, 0, 0.12, 0.22, 0.2793, 0.2798, 0.0714, 2.2, 2, 0.004), (3, 1, 0, 0.12, 0.22, 2.618, 0.187, 0.009, 0, 2, 0), (1, 1, 0, 0.06, -0.12, -2.1118, 0.2634, 0.0672, 2.2, 1, 0.004), (1, 1, 0, 0.06, -0.12, -1.7104, 0.2917, 0.0672, 2.2, 1, 0.004), (1, 1, 0, 0.06, -0.12, -1.309, 0.32, 0.0672, 2.2, 1, 0.004), (1, 1, 0, 0.06, -0.12, -0.9076, 0.2917, 0.0672, 2.2, 1, 0.004), (1, 1, 0, 0.06, -0.12, -0.5061, 0.2634, 0.0672, 2.2, 1, 0.004), (3, 1, 0, 0.06, -0.12, 1.8326, 0.176, 0.009, 0, 1, 0), (1, 1, 0, -0.28, -0.18, 1.8151, 0.1975, 0.0504, 2.2, 2, 0.004), (1, 1, 0, -0.28, -0.18, 2.2166, 0.2188, 0.0504, 2.2, 2, 0.004), (1, 1, 0, -0.28, -0.18, 2.618, 0.24, 0.0504, 2.2, 2, 0.004), (1, 1, 0, -0.28, -0.18, 3.0194, 0.2188, 0.0504, 2.2, 2, 0.004), (1, 1, 0, -0.28, -0.18, 3.4208, 0.1975, 0.0504, 2.2, 2, 0.004), (3, 1, 0, -0.28, -0.18, 5.7596, 0.132, 0.009, 0, 2, 0)]
@helper
def mark(kind, u, v, a, b, c):
    r, d = hypot(u, v), -1
    if kind == 1:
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
    g = floor(4 * rnd(i, j, 647))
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
        lift = mix(lift, smoothstep(d, 0, 0.045), on)
        ink = mix(ink, 1 * (hue > 0), on)
    return smoothstep(e, 0.006, 0.026), 1 + i + 3 * j, col, line, lift, ink
t    = lay()
r    = tile_random(t.id, seed=30).value
flow = fbm(freq=12, octaves=6, gain=0.6, seed=420)
d    = fine_detail(id=t.id, size=0.025, specks=0.3, pits=0.3, seed=314)
face = t.height.smoothstep(0.05, 0.4)
form = 0.42 * t.height + 1 * t.lift * 0.5
hollow = (1 - cavity(form, radius=0.012, strength=14)).clamp()
crest = curvature(form, radius=0.006, strength=9).convex.clamp()
glaze = t.kind_color * (1 + 0.25 * (r - 0.5) + 0.8 * (flow - 0.5)) * (0.82 + 0.36 * d.tone)
glaze = mix(glaze, "#3a3f30", (hollow * depth + 0.7 * t.line).clamp(0, 0.92))
glaze = mix(glaze, "#c9b48e", crest * thin * 0.7)
material(relief=0.012, tile_size=0.7, base=surface(albedo=mix(mix("#6d675c", "#978f81", d.tint), glaze, face),
    roughness=mix(0.9, 0.42 + 0.12 * flow + 0.1 * crest, face), height=form + 0.03 * flow * face + 0.01 * d.height - 0.04 * t.line))
