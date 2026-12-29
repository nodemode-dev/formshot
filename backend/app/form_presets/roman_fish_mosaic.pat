# Roman mosaic with fishes, 1.6 m across: grey, silver and red fishes swim past each other between short black water lines on white tesserae
vary  = 0.4       # how much the stones differ
shine = 0.35       # how polished they are
shades = ["#d8d1be", "#3a4248", "#8f9ca0", "#b9694c", "#a5472f", "#4d6b78"]
marks = [(1, 1, 0, -0.36, 0, 0, 0.56, 0.15, 0.85, 1, 0), (1, 1, 0, -0.34, -0.03, -0.0349, 0.5, 0.08, 0.85, 2, 0), (1, 1, 0, -0.34, 0.05, 0.0524, 0.48, 0.06, 0.85, 3, 0), (1, 1, 0, 0.13, 0, -0.6632, 0.22, 0.045, 1.4, 1, 0), (1, 1, 0, 0.13, 0, 0.6632, 0.22, 0.045, 1.4, 1, 0), (1, 1, 0, -0.12, -0.12, -0.3491, 0.2, 0.04, 1, 4, 0), (1, 1, 0, -0.1, 0.11, 0.4363, 0.15, 0.03, 1, 4, 0), (0, 1, 0, -0.27, -0.025, 0, 0.032, 0.032, 0, 0, 0), (0, 1, 0, -0.27, -0.025, 0, 0.017, 0.017, 0, 1, 0), (2, 1, 0, -0.27, 0, 0, 0.09, 0.01, 1.0472, 1, 0), (3, 1, 0, -0.45, 0.32, -0.0524, 0.3, 0.013, 0, 5, 0), (3, 1, 0, 0.05, 0.36, 0.0349, 0.36, 0.013, 0, 5, 0), (3, 1, 0, -0.1, -0.36, 0, 0.34, 0.013, 0, 5, 0), (3, 1, 0, -0.42, -0.28, 0, 0.16, 0.013, 0, 5, 0)]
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
    return d
@pixel(units=80, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.25 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.12 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.12 * (rnd(i, j, 23) - 0.5)
    e = min(0.47 - 0.12 * rnd(i, j, 24) - abs(qx + a * qy), 0.47 - 0.12 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 80 * j
    k = 0
    px, py = cx / 40 - floor(cx / 40) - 0.5, cy / 40 - floor(cy / 40) - 0.5
    if floor(cy / 40) % 2 == 1:
        px = 0 - px
    r, way = hypot(px, py), atan2(py, px)
    for kind, n, ph, ox, oy, an, a, b, c, hue, rim in marks:
        s = 6.2831853 / abs(n)
        q = way - ph
        q = q - s * floor(q / s + 0.5)
        if n < 0:
            q = abs(q)
        p, w = r * cos(q) - ox, r * sin(q) - oy
        if mark(kind, p * cos(an) + w * sin(an), w * cos(an) - p * sin(an), a, b, c) > 0:
            k = hue
    return smoothstep(e, 0.01, 0.14), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=474).value, tile_random(t.id, seed=144).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=190)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=747)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a89c86", "#cbbfa8", fbm(freq=90, octaves=5, gain=0.8, seed=465)) * (0.8 + 0.4 * soil)
material(relief=0.004, tile_size=1.6, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
