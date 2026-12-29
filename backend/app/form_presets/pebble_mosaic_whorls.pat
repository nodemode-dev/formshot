# Pebble mosaic with whorls, 1.6 m across: long pebbles set on edge turn in black and white whorls, garden courtyard of lindos
vary  = 0.25       # how much the stones differ
shine = 0.25       # how polished they are
shades = ["#d9d3c5", "#34353a", "#a9775a"]
@pixel(units=3, out="height id edge kind_color uv")
def lay(x, y):
    qx, qy = 0, 0
    k = 0
    i, j = floor(x), floor(y)
    p, q = x - i - 0.5, y - j - 0.5
    r, a = hypot(p, q), atan2(q, p) / 6.2831853
    turn = 1 - 2 * ((i + j) % 2)
    row = floor(r * 19)
    if r < 0.5:
        n = max(3, round(6.2831853 * (row + 0.5) * 0.52))
        s = a * n + 0.5 * (row % 2)
        t = r * 19 - row
        col = floor(s)
        e = 0.5 - 0.5 * hypot((s - col - 0.5) * 2.1, (t - 0.5) * 2.1) - 0.1 * rnd(col + 200, row + 60 * (i + 3 * j), 6)
        w = (a * 3 + turn * r * 2.6) + 8
        k = 1 * (w - floor(w) < 0.5)
        if row > 7.5:
            k = 1
        me = 1 + (col + 100) % n + 100 * row + 2048 * (i + 3 * j)
        qx, qy = 0.2 * (s - col - 0.5), 0.2 * (t - 0.5)
    else:
        c, d = x * 19, y * 19
        f, g = floor(c), floor(d)
        e = 0.46 - hypot(c - f - 0.5, d - g - 0.5) - 0.08 * rnd(f, g, 7)
        k, me = 2, 20480 + f + 60 * g
        qx, qy = 0.2 * (c - f - 0.5), 0.2 * (d - g - 0.5)
    return smoothstep(e, 0.01, 0.4), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=388).value, tile_random(t.id, seed=286).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=336)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=193)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#7d7466", "#9f9685", fbm(freq=90, octaves=5, gain=0.8, seed=875)) * (0.8 + 0.4 * soil)
material(relief=0.007, tile_size=1.6, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
