# Windmill pattern tile, 1.2 m across: four oblong white marble tiles sail round a small blue square, quiet grey veins
polish = 0.75       # how much shine is left
veins  = 0.5       # how strongly the stone is veined
shades = ["#dad7cf", "#33517c"]
pieces = [(0, 1, 0.5), (0, 2.5, 1), (0, 2, 2.5), (0, 0.5, 2), (1, 1.5, 1.5)]
sides = [[(0, 1, 0, 1), (-1, 0, 2, 1), (0, -1, 1, 1), (1, 0, 0, 1)], [(0, 1, 0, 1), (-1, 0, 3, 1), (0, -1, 2, 1), (1, 0, -2, 1)], [(0, 1, -2, 1), (-1, 0, 3, 1), (0, -1, 3, 1), (1, 0, -1, 1)], [(0, 1, -1, 1), (-1, 0, 1, 1), (0, -1, 3, 1), (1, 0, 0, 1)], [(0, 1, -1, 1), (-1, 0, 2, 1), (0, -1, 2, 1), (1, 0, -1, 1)]]
@pixel(units=4, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x * 3, y * 3.000000
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    wx, wy = 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        qx = x - 3 * round((x - ox) / 3)
        qy = y - 3 * round((y - oy) / 3)
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * qx + ny * qy + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, wx, wy = inside, real, c, ox + x - qx, oy + y - qy
    me = 1 + (round(wx * 20) + 960) % 240 + 240 * ((round(wy * 20) + 960) % 240)
    return smoothstep(e, 0.018, 0.063), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=667).value
d    = fine_detail(id=t.id, size=0.04, specks=0.35, pits=0.2, cracks=0.15, seed=101)
vein = warp(fbm(freq=6, octaves=7, gain=0.6, mode="ridged", seed=183), amount=0.05, freq=6, octaves=4, seed=170).smoothstep(0.6, 0.95)
cloud = fbm(freq=13, octaves=6, gain=0.62, seed=228)
stone = t.kind_color * (0.62 + 0.76 * d.tone) * (1 + 0.12 * (r - 0.5) + 0.5 * (cloud - 0.5))
stone = mix(stone, mix("#e8e2d6", "#6d7276", r.threshold(0.75)), vein * veins * (0.3 + 0.7 * tile_random(t.id, seed=254).value))
joint = mix("#7d776b", "#a39c8e", d.tint)
material(relief=0.0025, tile_size=1.2, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.5 - 0.36 * polish + 0.12 * d.tone + 0.08 * cloud, t.height), height=0.8 * t.height + 0.08 * d.height + 0.07 * r))
