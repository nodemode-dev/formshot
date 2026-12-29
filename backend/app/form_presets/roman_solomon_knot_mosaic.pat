# Roman mosaic with interlaced loops, 1.6 m across: two long loops link in every octagon, grey blue and red cords on white with black outlines, villa floor
vary  = 0.45       # how much the stones differ
shine = 0.35       # how polished they are
shades = ["#d9d0ba", "#2d2c2d", "#c0935a", "#96442f", "#6f7f8a", "#cdbf9f"]
@pixel(units=64, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.25 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.12 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.12 * (rnd(i, j, 23) - 0.5)
    e = min(0.47 - 0.12 * rnd(i, j, 24) - abs(qx + a * qy), 0.47 - 0.12 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 64 * j
    k = 0
    p, q = (cx % 32) / 16 - 1, (cy % 32) / 16 - 1
    a, b = abs(box(p, q, 0.68, 0.3, 0.3)), abs(box(p, q, 0.3, 0.68, 0.3))
    g = abs(p) + abs(q)
    if abs(max(max(abs(p), abs(q)), g * 0.7071) - 0.93) < 0.04:
        k = 1
    if g > 1.55:
        k = 2
    if p * q > 0:
        d, w = a, b
        c = 3
        if a > 0.15:
            d, c = b, 4
    else:
        d, c = b, 4
        if b > 0.15:
            d, c = a, 3
    if d < 0.15:
        k = c
        if d > 0.09:
            k = 1
        elif d < 0.03:
            k = 5
    return smoothstep(e, 0.01, 0.14), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=83).value, tile_random(t.id, seed=813).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=399)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=658)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a89c86", "#cbbfa8", fbm(freq=90, octaves=5, gain=0.8, seed=188)) * (0.8 + 0.4 * soil)
material(relief=0.004, tile_size=1.6, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
