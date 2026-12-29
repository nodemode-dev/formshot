# Penny tile floor with flowers, 60 cm across: white penny rounds with black six-petal flowers and red hearts in regular rows, bathroom of the twenties
vary  = 0.12       # how much the stones differ
shine = 0.95       # how polished they are
shades = ["#dad8ce", "#2b2b2e", "#a83a2c"]
@pixel(units=24, out="height id edge kind_color uv")
def lay(x, y):
    qx, qy = 0, 0
    h = 1
    e, cx, cy, me = -9, 0, 0, 0
    for m in range(9):
        j = floor(y) + m % 3 - 1
        i = floor(x - 0.5 * (j % 2)) + floor(m / 3) - 1
        u, v = x - 0.5 * (j % 2) - i - 0.5, (y - j - 0.5) * 0.875
        if 0.47 - hypot(u, v) > e:
            e, cx, cy, me, qx, qy = 0.47 - hypot(u, v), (i + 24) % 24, (j + 24) % 24, 1 + (i + 24) % 24 + 24 * ((j + 24) % 24), u, v
    k = 0
    j = cy % 8
    i = (cx + 3 * (floor(cy / 8) % 2)) % 6
    a = abs(j - 4)
    if a < 0.5:
        k = 1 * (i == 2 or i == 4) + 2 * (i == 3)
    elif a < 1.5:
        k = 1 * (i == 2 or i == 3)
    return smoothstep(e, 0.01, 0.16), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=799).value, tile_random(t.id, seed=169).value
d    = fine_detail(id=t.id, size=0.02, specks=0.15, pits=0.25, seed=739)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=134)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#8d8a82", "#b5b1a6", fbm(freq=90, octaves=5, gain=0.8, seed=472)) * (0.8 + 0.4 * soil)
material(relief=0.006, tile_size=0.6, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
