# Opus signinum floor, 1.2 m across: pink mortar of crushed tile with white marble dots in a lozenge lattice, roman terrace and cistern floor
vary  = 0.3       # how much the stones differ
shine = 0.35       # how polished they are
shades = ["#b98570", "#e0d9c8"]
@pixel(units=48, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    a = 0.25 * (rnd(i, j, 21) - 0.5)
    qx, qy = x - i - 0.5 - 0.12 * (rnd(i, j, 22) - 0.5), y - j - 0.5 - 0.12 * (rnd(i, j, 23) - 0.5)
    e = min(0.47 - 0.12 * rnd(i, j, 24) - abs(qx + a * qy), 0.47 - 0.12 * rnd(i, j, 25) - abs(qy - a * qx))
    cx, cy, me = i + 0.5, j + 0.5, 1 + i + 48 * j
    k = 0
    u, v = floor(cx), floor(cy)
    on = ((u + v) % 12 == 0 or (u - v + 48) % 12 == 0) and (u + v) % 2 == 0
    k = 1 * on
    e = (min(0.30 - abs(qx + a * qy), 0.30 - abs(qy - a * qx))) * on - 0.2 * (1 - on)
    return smoothstep(e, 0.01, 0.08), me, e, shades[k], (qx, qy)
t    = lay()
r, q = tile_random(t.id, seed=765).value, tile_random(t.id, seed=195).value
d    = fine_detail(id=t.id, size=0.02, specks=0.3, pits=0.25, seed=633)
soil = fbm(freq=5, octaves=7, gain=0.64, seed=664)
face = t.height.smoothstep(0.05, 0.5)
stone = t.kind_color * (1 + 1.1 * vary * (r - 0.5)) * (0.72 + 0.56 * d.tone)
stone = mix(stone, mix("#b98f62", "#5d6a72", q.threshold(0.5)), 0.35 * vary * abs(2 * q - 1))
stone = mix(stone, "#8d7f69", 0.35 * soil.smoothstep(0.5, 0.75))
mortar = mix("#a06a55", "#c49a84", fbm(freq=90, octaves=5, gain=0.8, seed=454)) * (0.8 + 0.4 * soil)
chip = rocks(size=0.022, smallest=0.004, seed=77)
crumbs = palette(id=chip.id, colors=[(0, "#b57560"), (0.5, "#a45a42"), (0.8, "#c9a68e"), (0.95, "#d9d0be")], size=0.02, seed=78)
mortar = mix(mortar, crumbs, chip.height.smoothstep(0.45, 0.6)) * (0.8 + 0.4 * d.tone)
material(relief=0.0025, tile_size=1.2, base=surface(albedo=mix(mortar, stone, face),
    roughness=mix(0.93, 0.62 - 0.45 * shine + 0.16 * soil + 0.08 * d.tone, face), height=0.7 * t.height + (0.22 * q + 0.06 * soil) * face + 0.05 * d.height + 0.12 * chip.height))
