# Bottle bottom mosaic, 90 cm across: green, brown and clear glass bottle ends set in mortar, knurled rims and a dimple in the middle
vary  = 0.3       # how much the stones differ
shine = 1.0       # how polished they are
shades = ["#3f6b3c", "#5a3a1e", "#a9c4b4", "#2a5038", "#7fa06a"]
@pixel(units=10, out="height id edge kind_color uv")
def lay(x, y):
    qx, qy = 0, 0
    y = y + 0.4
    h = 1
    e, cx, cy, me = -9, 0, 0, 0
    for m in range(9):
        j = floor(y) + m % 3 - 1
        i = floor(x - 0.5 * (j % 2)) + floor(m / 3) - 1
        u, v = x - 0.5 * (j % 2) - i - 0.5, (y - j - 0.5) * 0.9
        if 0.47 - hypot(u, v) > e:
            e, cx, cy, me, qx, qy = 0.47 - hypot(u, v), (i + 10) % 10, (j + 10) % 10, 1 + (i + 10) % 10 + 10 * ((j + 10) % 10), u, v
    k = 0
    r, a = hypot(qx, qy), atan2(qy, qx)
    e = 0.46 - r + 0.0
    pin = 0.5 + 0.5 * cos(a * 28)
    form = smoothstep(r, 0.46, 0.38) * 0.7 - 0.35 * smoothstep(r, 0.3, 0.12) + 0.12 * pin * smoothstep(abs(r - 0.37), 0.05, 0.02) + 0.12 * smoothstep(abs(r - 0.2), 0.03, 0.0)
    e = form
    k = floor(rnd(cx, cy, 5) * 5)
    return smoothstep(e, 0.01, 0.05), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=201).value, tile_random(t.id, seed=159).value
d    = fine_detail(id=t.id, size=0.02, specks=0.1, pits=0.25, seed=61)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=860)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#938b7d", "#b9b0a0", fbm(freq=90, octaves=5, gain=0.8, seed=194)) * (0.8 + 0.4 * soil)
material(relief=0.02, tile_size=0.9, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height + 0.55 * t.edge * face))
