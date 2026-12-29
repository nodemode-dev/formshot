# Byzantine mosaic of gold and blue glass, 90 cm across: gold leaf cubes set at a slant so each catches the light, lozenges of deep blue, red and green smalti
vary  = 0.4       # how much the stones differ
shine = 0.85       # how polished they are
shades = ["#e0b352", "#24407f", "#a33a2c", "#d9d3c2", "#2f7a5c", "#2a8a92"]
marks = [(5, 1, 0, 0, 0, 0.7854, 0.33, 0.33, 0, 1, 0), (5, 1, 0, 0, 0, 0.7854, 0.285, 0.285, 0, 2, 0), (5, 1, 0, 0, 0, 0.7854, 0.25, 0.25, 0, 0, 0), (1, 8, 0, 0.05, 0, 0, 0.15, 0.04, 1, 3, 0), (0, 1, 0, 0, 0, 0, 0.06, 0.06, 0, 1, 0), (0, 1, 0, 0, 0, 0, 0.03, 0.03, 0, 4, 0), (0, 4, 0.7854, 0.707, 0, 0, 0.15, 0.15, 0, 5, 0), (0, 4, 0.7854, 0.707, 0, 0, 0.1, 0.1, 0, 4, 0), (0, 4, 0.7854, 0.707, 0, 0, 0.05, 0.05, 0, 1, 0)]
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
@pixel(units=48, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.25 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.12 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.12 * (rnd(i, j, 23) - 0.5)
    e = min(0.47 - 0.12 * rnd(i, j, 24) - abs(qx + a * qy), 0.47 - 0.12 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 48 * j
    k = 0
    px, py = cx / 24 - floor(cx / 24) - 0.5, cy / 24 - floor(cy / 24) - 0.5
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
r, q = tile_random(t.id, seed=115).value, tile_random(t.id, seed=173).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=495)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=658)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#d99a3a", "#355a8a", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#8a7f6d", "#a99d88", fbm(freq=90, octaves=5, gain=0.8, seed=444)) * (0.8 + 0.4 * soil)
gold = ((r * 0 + t.kind_color).r - (t.kind_color).b).smoothstep(0.42, 0.5) * face
material(relief=0.006, tile_size=0.9, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), metallic=gold, height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height + 0.9 * (t.uv.x * (q - 0.5) + t.uv.y * (r - 0.5)) * face))
