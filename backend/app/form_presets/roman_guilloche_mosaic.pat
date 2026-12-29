# Roman mosaic with guilloche braid, 1.4 m across: two-strand cable in red, ochre and white with a black outline, bands of braid on a white pavement
vary  = 0.45       # how much the stones differ
shine = 0.35       # how polished they are
shades = ["#d9d0ba", "#2d2c2d", "#d9d0ba", "#c0935a", "#96442f"]
@pixel(units=64, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.25 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.12 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.12 * (rnd(i, j, 23) - 0.5)
    e = min(0.47 - 0.12 * rnd(i, j, 24) - abs(qx + a * qy), 0.47 - 0.12 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 64 * j
    k = 0
    v = cy % 32 - 16
    m = floor(cx / 8 + 0.5)
    s = 1 - 2 * (m % 2)
    f = 5 * sin(0.3926991 * cx) * s
    o1, o2 = (v - f) * 0.8, (v + f) * 0.8
    if abs(o1) < 4.4:
        w = o1
    else:
        w = o2
    if abs(w) < 4.4:
        k = 1 + (w > -3.4) + (w > -1.3) + (w > 0.9) - (w > 3.4) * 3
    if abs(abs(v) - 13.5) < 1:
        k = 1
    return smoothstep(e, 0.01, 0.14), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=370).value, tile_random(t.id, seed=40).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=406)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=403)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#9d917c", "#bdb19a", fbm(freq=90, octaves=5, gain=0.8, seed=393)) * (0.8 + 0.4 * soil)
material(relief=0.004, tile_size=1.4, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
