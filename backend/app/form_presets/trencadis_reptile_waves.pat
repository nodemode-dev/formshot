# Trencadis in winding bands, 1.6 m across: cracked tile pieces run in snaking bands of green, turquoise and lemon with plate rims, sun-bleached cement
vary  = 0.4       # how much the stones differ
shine = 0.95       # how polished they are
shades = ["#d8d5c8", "#3a8f5c", "#23807f", "#8dbb4a", "#e0c94a", "#c0452f"]
@pixel(units=26, out="height id edge kind_color uv")
def lay(x, y):
    near, far, cx, cy, me = 99, 99, 0, 0, 0
    for m in range(9):
        i, j = floor(x) + m % 3 - 1, floor(y) + floor(m / 3) - 1
        u, v = i + 0.1 + 0.8 * rnd(i % 26, j % 26, 31), j + 0.1 + 0.8 * rnd(i % 26, j % 26, 32)
        d = hypot(x - u, y - v)
        if d < near:
            near, cx, cy, me = d, u, v, 1 + i % 26 + 26 * (j % 26)
    e = 9
    for m in range(25):
        i, j = floor(x) + m % 5 - 2, floor(y) + floor(m / 5) - 2
        u, v = i + 0.1 + 0.8 * rnd(i % 26, j % 26, 31), j + 0.1 + 0.8 * rnd(i % 26, j % 26, 32)
        w = hypot(u - cx, v - cy)
        if w > 0.001:
            e = min(e, ((u + cx) / 2 - x) * (u - cx) / w + ((v + cy) / 2 - y) * (v - cy) / w)
    qx, qy = x - cx, y - cy
    k = 0
    z = cy + 2.4 * sin(0.4833219 * cx) + 1.2 * sin(0.2416610 * cx + 1)
    s = (z + 52) % 13
    k = 1 * (s > 2) + (s > 4) + (s > 7) + (s > 9) - (s > 11) * 4
    if rnd(me, 4, 18) > 0.93:
        k = 5
    return smoothstep(e, 0.01, 0.17), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=231).value, tile_random(t.id, seed=257).value
d    = fine_detail(id=t.id, size=0.02, specks=0.15, pits=0.25, seed=603)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=398)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#b0a898", "#d0c8b8", fbm(freq=90, octaves=5, gain=0.8, seed=416)) * (0.8 + 0.4 * soil)
material(relief=0.006, tile_size=1.6, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
