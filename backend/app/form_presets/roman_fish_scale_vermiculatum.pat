# Roman mosaic of shaded scales, 1.2 m across: tiny stones follow the round edge of each scale, one row fades from white to dark red, the next from dark to light
vary  = 0.45       # how much the stones differ
shine = 0.35       # how polished they are
shades = ["#e0d8c4", "#dccfb2", "#d2b88a", "#c79f63", "#b97f48", "#a9603a", "#93432f", "#73302a", "#2f2b2b"]
@pixel(units=4, out="height id edge kind_color uv")
def lay(x, y):
    k = 0
    n = floor(2 * y)
    off = 0.5 * ((n + 16) % 2)
    i = floor(x - off)
    if hypot(x - off - i - 0.5, y - n * 0.5) > 0.5:
        n = n + 1
        off = 0.5 * ((n + 16) % 2)
        i = floor(x - off)
    u, v = x - off - i - 0.5, y - n * 0.5
    r = hypot(u, v)
    own = 1 + (i + 8) % 4 + 4 * ((n + 16) % 8)
    s = min(r, 0.7) * 20
    row = floor(s)
    many = max(1, round((row + 0.5) * 3.1416 * 1.05))
    a = atan2(v, u) / 3.1415927 * many
    col = floor(a)
    e = min(min(s - row, row + 1 - s), min(a - col, col + 1 - a) * 0.95) - 0.07 * rnd(own + 40 * row, col, 5)
    k = clamp(row, 0, 8)
    if (n + 16) % 2 == 1:
        k = 8 - k
    me = 40 + col + 90 * row + 2048 * own
    qx, qy = 0.1 * (s - row - 0.5), 0.1 * (a - col - 0.5)
    return smoothstep(e, 0.01, 0.14), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=813).value, tile_random(t.id, seed=195).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=441)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=616)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#8b7d69", "#ab9d86", fbm(freq=90, octaves=5, gain=0.8, seed=630)) * (0.8 + 0.4 * soil)
material(relief=0.0035, tile_size=1.2, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
