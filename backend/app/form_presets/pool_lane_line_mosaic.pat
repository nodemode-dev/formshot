# Swimming pool mosaic with lane lines, 1.6 m across: small aqua glazed squares crossed by a black lane line with a white edge, lido of the thirties
vary  = 0.22       # how much the stones differ
shine = 1.0       # how polished they are
shades = ["#6fb3bd", "#83c1c6", "#5fa3b3", "#dbdcd3", "#26303a"]
@pixel(units=40, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.03 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.03 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.03 * (rnd(i, j, 23) - 0.5)
    e = min(0.46 - 0.03 * rnd(i, j, 24) - abs(qx + a * qy), 0.46 - 0.03 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 40 * j
    k = 0
    v = cx % 40 - 20
    k = floor(3 * rnd(cx, cy, 8))
    if abs(v) < 5:
        k = 4
    if abs(abs(v) - 5.5) < 0.6:
        k = 3
    if abs(abs(v) - 15.5) < 0.6 and cy % 4 < 2:
        k = 3
    return smoothstep(e, 0.01, 0.14), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=398).value, tile_random(t.id, seed=756).value
d    = fine_detail(id=t.id, size=0.02, specks=0.15, pits=0.25, seed=298)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=343)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#8fc9c4", "#4f93a8", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a9aeaa", "#cfd2cc", fbm(freq=90, octaves=5, gain=0.8, seed=709)) * (0.8 + 0.4 * soil)
material(relief=0.0025, tile_size=1.6, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
