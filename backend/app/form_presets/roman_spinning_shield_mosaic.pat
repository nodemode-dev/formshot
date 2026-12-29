# Roman mosaic shield of whirling triangles, 2 m across: rings of black and white triangles grow outward in a twisted wheel, set in a white-lined square with red corners
vary  = 0.35       # how much the stones differ
shine = 0.35       # how polished they are
shades = ["#d9d0ba", "#2d2c2d", "#96442f", "#c0935a"]
@pixel(units=96, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.25 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.12 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.12 * (rnd(i, j, 23) - 0.5)
    e = min(0.47 - 0.12 * rnd(i, j, 24) - abs(qx + a * qy), 0.47 - 0.12 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 96 * j
    k = 0
    u, v = cx - 48, cy - 48
    r, a = hypot(u, v), atan2(v, u) / 6.2831853
    if r < 45:
        z = log(max(r, 5) / 5) * 4.1
        ring = floor(z)
        t = a * 24 + 0.5 * ring
        k = 1 * (abs(t - floor(t) - 0.5) * 2 > z - ring)
        if r < 7:
            k = 2 + (r < 4) - 3 * (r < 2)
    elif r < 47:
        k = 1
    else:
        g = max(abs(u), abs(v))
        k = 2 - 2 * (abs(g - 46) < 1.1)
    return smoothstep(e, 0.01, 0.18), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=569).value, tile_random(t.id, seed=351).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=269)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=44)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a89c86", "#cbbfa8", fbm(freq=90, octaves=5, gain=0.8, seed=146)) * (0.8 + 0.4 * soil)
material(relief=0.004, tile_size=2, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
