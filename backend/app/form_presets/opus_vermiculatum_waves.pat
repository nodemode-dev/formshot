# Vermiculatum mosaic of flowing water, 1 m across: worm-like rows of tiny stones run along the waves, deep blue to foam white and sea green
vary  = 0.4       # how much the stones differ
shine = 0.5       # how polished they are
shades = ["#dfe0d6", "#b5cdc6", "#7fb0a8", "#4a8c92", "#2f6786", "#26497a", "#1f2f55"]
@pixel(units=4, out="height id edge kind_color uv")
def lay(x, y):
    k = 0
    f = 0.22 * sin(3.1415927 * x) + 0.06 * sin(6.2831853 * x + 1)
    g = 0.22 * 3.1415927 * cos(3.1415927 * x) + 0.06 * 6.2831853 * cos(6.2831853 * x + 1)
    v = (y - f) * 14
    row = floor(v)
    s = x * 13 + 0.5 * (row % 2) + 1.4 * sin(3.1415927 * x + 2.2)
    col = floor(s)
    many = 0.93 / hypot(1, g)
    e = min(min(v - row, row + 1 - v) * hypot(1, 0) * many, min(s - col, col + 1 - s)) - 0.08 * rnd((col + 52) % 52, (row + 56) % 56, 5)
    z = (row + 56) % 14
    k = floor(abs(z - 6.5))
    me = 1 + (col + 52) % 52 + 52 * ((row + 56) % 56)
    qx, qy = 0.1 * (s - col - 0.5), 0.1 * (v - row - 0.5)
    return smoothstep(e, 0.01, 0.14), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=532).value, tile_random(t.id, seed=606).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=80)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=241)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#6fa58a", "#2f4f86", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#7f8584", "#a5aaa5", fbm(freq=90, octaves=5, gain=0.8, seed=11)) * (0.8 + 0.4 * soil)
material(relief=0.0035, tile_size=1, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
