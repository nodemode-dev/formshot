# Roman mosaic with small florets, 90 cm across: plain white tesserae strewn with little flowers of black and red stones in staggered rows, white heart in each
vary  = 0.55       # how much the stones differ
shine = 0.35       # how polished they are
shades = ["#d9d0ba", "#2d2c2d", "#96442f"]
@pixel(units=48, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.25 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.12 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.12 * (rnd(i, j, 23) - 0.5)
    e = min(0.47 - 0.12 * rnd(i, j, 24) - abs(qx + a * qy), 0.47 - 0.12 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 48 * j
    k = 0
    u, v = abs(floor(cx) % 12 - 6), abs((floor(cy) + 6 * (floor(cx / 12) % 2)) % 12 - 6)
    if u + v < 3 and u * v < 1 and u + v > 0:
        k = 1
    if u == 1 and v == 1:
        k = 2
    return smoothstep(e, 0.01, 0.14), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=632).value, tile_random(t.id, seed=18).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=188)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=605)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#93866f", "#b5a88f", fbm(freq=90, octaves=5, gain=0.8, seed=335)) * (0.8 + 0.4 * soil)
material(relief=0.004, tile_size=0.9, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
