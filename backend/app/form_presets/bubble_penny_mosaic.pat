# Round tile mosaic in three sizes, 50 cm across: large, middle and small glazed discs fill each other like bubbles, sea glass green, milk and sand
vary  = 0.25       # how much the stones differ
shine = 0.95       # how polished they are
shades = ["#8fb8a8", "#dcdacd", "#5f9488", "#cdb98f", "#b5d0c4"]
dots = [(1.87, 2.23, 0.46), (2.08, 1.3, 0.46), (2.1, 0.15, 0.46), (1.12, 1.16, 0.46), (1.11, 2.81, 0.46), (2.82, 2.38, 0.46), (0.31, 0.31, 0.46), (0.35, 1.79, 0.29), (2.77, 0.9, 0.29), (0.92, 1.99, 0.29), (0.34, 1.11, 0.29), (2.73, 1.47, 0.17), (1.28, 0.51, 0.17), (0.48, 2.33, 0.17), (1.67, 0.78, 0.17), (2.5, 1.81, 0.17), (1.37, 1.81, 0.17), (0.8, 0.64, 0.1), (2.27, 0.71, 0.1), (2.77, 0.02, 0.1), (2.89, 1.74, 0.1), (1.56, 0.4, 0.1), (0.36, 2.62, 0.1), (1.59, 1.62, 0.1), (0.97, 0.47, 0.1), (1.29, 2.2, 0.1), (0.03, 1.44, 0.1), (2.67, 0.49, 0.1), (0.59, 1.46, 0.1), (2.68, 0.27, 0.1), (2.48, 0.6, 0.1), (0.65, 0.81, 0.1), (0.75, 1.61, 0.1)]
@pixel(units=6, out="height id edge kind_color uv")
def lay(x, y):
    qx, qy = 0, 0
    k = 0
    e, me = -9, 0
    for bx1, by1, br in dots:
        u, v = x - bx1 - 3 * floor((x - bx1) / 3 + 0.5), y - by1 - 3 * floor((y - by1) / 3 + 0.5)
        d = br - hypot(u, v)
        if d > e:
            e, qx, qy = d, 0.4 * u, 0.4 * v
            me = 1 + round((x - u) * 20) % 120 + 121 * (round((y - v) * 20) % 120)
    k = floor(5 * rnd(me, 7, 3))
    return smoothstep(e, 0.01, 0.09), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=508).value, tile_random(t.id, seed=326).value
d    = fine_detail(id=t.id, size=0.02, specks=0.15, pits=0.25, seed=168)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=617)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a09a8d", "#c6c0b2", fbm(freq=90, octaves=5, gain=0.8, seed=403)) * (0.8 + 0.4 * soil)
material(relief=0.008, tile_size=0.5, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
