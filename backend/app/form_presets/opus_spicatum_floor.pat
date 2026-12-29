# Opus spicatum brick floor, 1.2 m across: little roman bricks on edge lean left and right in ears of wheat, worn red, buff and brown clay
vary  = 0.5       # how much the stones differ
shine = 0.05       # how polished they are
shades = ["#a5573a", "#bd8357", "#83432f"]
@pixel(units=12, out="height id edge kind_color uv")
def lay(x, y):
    k = 0
    row = floor(y / 1.5)
    s = 1 - 2 * (row % 2)
    v = y / 1.5 - row
    u = x * 2 + s * v * 2.2
    i = floor(u)
    f = u - i
    e = min(min(f, 1 - f) * 0.34, min(v, 1 - v) * 1.4) - 0.03 * abs(fbm(x, y, 0.4, 0.4, 14, 3))
    me = 1 + (i + 96) % 24 + 24 * row
    k = floor(3 * rnd(me, 3, 9))
    qx, qy = f - 0.5, v - 0.5
    return smoothstep(e, 0.01, 0.09), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=600).value, tile_random(t.id, seed=322).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=172)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=813)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a2967f", "#c0b49c", fbm(freq=90, octaves=5, gain=0.8, seed=735)) * (0.8 + 0.4 * soil)
material(relief=0.008, tile_size=1.2, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height))
