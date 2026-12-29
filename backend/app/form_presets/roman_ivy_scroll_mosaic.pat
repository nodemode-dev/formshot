# Roman mosaic with ivy scroll, 1.5 m across: a black vine waves from side to side with heart-shaped ivy leaves and red berries on white stone
vary  = 0.35       # how much the stones differ
shine = 0.35       # how polished they are
shades = ["#d9d0ba", "#2d2c2d", "#96442f", "#6f7f8a"]
marks = [(2, 1, 0, -0.25, 0, 1.5708, 0.25, 0.028, 1.7453, 1, 0), (2, 1, 0, 0.25, 0, -1.5708, 0.25, 0.028, 1.7453, 1, 0), (2, 1, 0, -0.06, 0.3, -1.0472, 0.09, 0.018, 2.0944, 3, 0), (2, 1, 0, 0.44, -0.3, 2.0944, 0.09, 0.018, 2.0944, 3, 0), (1, 1, 0, -0.44, 0.12, 2.1817, 0.17, 0.055, 0.8, 3, 0), (1, 1, 0, 0.06, -0.12, -0.9599, 0.17, 0.055, 0.8, 3, 0), (3, 1, 0, -0.25, 0.25, -1.5708, 0.16, 0.014, 0, 1, 0), (1, 1, 0, -0.25, 0.14, -1.0472, 0.24, 0.075, 0.7, 1, 0), (1, 1, 0, -0.25, 0.14, -2.0944, 0.24, 0.075, 0.7, 1, 0), (1, 1, 0, -0.25, 0.14, -1.5708, 0.3, 0.085, 0.8, 1, 0), (3, 1, 0, 0.25, -0.25, 1.5708, 0.16, 0.014, 0, 1, 0), (1, 1, 0, 0.25, -0.14, 2.0944, 0.24, 0.075, 0.7, 1, 0), (1, 1, 0, 0.25, -0.14, 1.0472, 0.24, 0.075, 0.7, 1, 0), (1, 1, 0, 0.25, -0.14, 1.5708, 0.3, 0.085, 0.8, 1, 0), (0, 1, 0, 0.42, 0.3, 0, 0.035, 0.035, 0, 2, 0), (0, 1, 0, 0.48, 0.36, 0, 0.035, 0.035, 0, 2, 0)]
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
@pixel(units=72, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.25 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.12 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.12 * (rnd(i, j, 23) - 0.5)
    e = min(0.47 - 0.12 * rnd(i, j, 24) - abs(qx + a * qy), 0.47 - 0.12 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 72 * j
    k = 0
    px, py = cx / 36 - floor(cx / 36) - 0.5, cy / 36 - floor(cy / 36) - 0.5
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
r, q = tile_random(t.id, seed=812).value, tile_random(t.id, seed=150).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=248)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=761)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a89c86", "#cbbfa8", fbm(freq=90, octaves=5, gain=0.8, seed=691)) * (0.8 + 0.4 * soil)
material(relief=0.004, tile_size=1.5, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
