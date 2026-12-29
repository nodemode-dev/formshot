# Trencadis with sun medallions, 1.4 m across: broken glazed tiles in yellow, orange and blue make rayed suns among white shards, park bench in barcelona
vary  = 0.3       # how much the stones differ
shine = 0.95       # how polished they are
shades = ["#dcd9cd", "#d9a42e", "#c8562c", "#24539a", "#e6d9a0", "#2f8f86"]
marks = [(4, 1, 0, 0, 0, 0, 0.47, 10, 0.28, 1, 0), (0, 1, 0, 0, 0, 0, 0.27, 0.27, 0, 2, 0), (0, 1, 0, 0, 0, 0, 0.19, 0.19, 0, 3, 0), (0, 1, 0, 0, 0, 0, 0.1, 0.1, 0, 4, 0), (0, 4, 0.7854, 0.707, 0, 0, 0.15, 0.15, 0, 5, 0), (0, 4, 0.7854, 0.707, 0, 0, 0.07, 0.07, 0, 3, 0)]
@helper
def mark(kind, u, v, a, b, c):
    r, d = hypot(u, v), -1
    if kind == 0:
        d = (1 - hypot(u / a, v / b)) * min(a, b)
    elif kind == 4:
        d = a * (1 - c + c * abs(cos(atan2(v, u) * b / 2)) ** 0.7) - r
    return d
@pixel(units=32, out="height id edge kind_color uv")
def lay(x, y):
    near, far, cx, cy, me = 99, 99, 0, 0, 0
    for m in range(9):
        i, j = floor(x) + m % 3 - 1, floor(y) + floor(m / 3) - 1
        u, v = i + 0.1 + 0.8 * rnd(i % 32, j % 32, 31), j + 0.1 + 0.8 * rnd(i % 32, j % 32, 32)
        d = hypot(x - u, y - v)
        if d < near:
            near, cx, cy, me = d, u, v, 1 + i % 32 + 32 * (j % 32)
    e = 9
    for m in range(25):
        i, j = floor(x) + m % 5 - 2, floor(y) + floor(m / 5) - 2
        u, v = i + 0.1 + 0.8 * rnd(i % 32, j % 32, 31), j + 0.1 + 0.8 * rnd(i % 32, j % 32, 32)
        w = hypot(u - cx, v - cy)
        if w > 0.001:
            e = min(e, ((u + cx) / 2 - x) * (u - cx) / w + ((v + cy) / 2 - y) * (v - cy) / w)
    qx, qy = x - cx, y - cy
    k = 0
    px, py = cx / 16 - floor(cx / 16) - 0.5, cy / 16 - floor(cy / 16) - 0.5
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
    return smoothstep(e, 0.01, 0.16), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=321).value, tile_random(t.id, seed=855).value
d    = fine_detail(id=t.id, size=0.02, specks=0.15, pits=0.25, seed=325)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=132)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a39c8e", "#c9c2b3", fbm(freq=90, octaves=5, gain=0.8, seed=810)) * (0.8 + 0.4 * soil)
material(relief=0.006, tile_size=1.4, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
