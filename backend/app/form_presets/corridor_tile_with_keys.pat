# Corridor pattern tile, 1.8 m across: long slabs in broken bond, every joint locked by a small square key of black stone
polish = 0.5       # how much shine is left
veins  = 0.4       # how strongly the stone is veined
shades = ["#b7a58a", "#2d2c2c", "#9d8b72"]
pieces = [(0, 2, 1), (1, 4.5, 0.5), (2, 4.5, 2), (0, 2, 2.5), (2, 1, 4), (0, 3.5, 4)]
sides = [[(0, 1, 0, 1), (-1, 0, 4, 1), (0, -1, 2, 1), (1, 0, 0, 1)], [(0, 1, 0, 1), (-1, 0, 5, 1), (0, -1, 1, 1), (1, 0, -4, 1)], [(0, 1, -1, 1), (-1, 0, 5, 1), (0, -1, 3, 1), (1, 0, -4, 1)], [(1, 0, 0, 1), (0, 1, -2, 1), (-1, 0, 4, 1), (0, -1, 3, 1)], [(0, 1, -3, 1), (-1, 0, 2, 1), (0, -1, 5, 1), (1, 0, 0, 1)], [(0, 1, -3, 1), (-1, 0, 5, 1), (0, -1, 5, 1), (1, 0, -2, 1)]]
@pixel(units=3, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x * 5, y * 5.000000
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    wx, wy = 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        qx = x - 5 * round((x - ox) / 5)
        qy = y - 5 * round((y - oy) / 5)
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * qx + ny * qy + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, wx, wy = inside, real, c, ox + x - qx, oy + y - qy
    me = 1 + (round(wx * 20) + 1200) % 300 + 300 * ((round(wy * 20) + 1200) % 300)
    return smoothstep(e, 0.03, 0.09), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=825).value
d    = fine_detail(id=t.id, size=0.04, specks=0.35, pits=0.2, cracks=0.15, seed=351)
vein = warp(fbm(freq=6, octaves=7, gain=0.6, mode="ridged", seed=557), amount=0.05, freq=6, octaves=4, seed=492).smoothstep(0.6, 0.95)
cloud = fbm(freq=13, octaves=6, gain=0.62, seed=674)
stone = t.kind_color * (0.62 + 0.76 * d.tone) * (1 + 0.35 * (r - 0.5) + 0.5 * (cloud - 0.5))
stone = mix(stone, mix("#e8e2d6", "#3a3530", r.threshold(0.75)), vein * veins * (0.3 + 0.7 * tile_random(t.id, seed=408).value))
joint = mix("#7d776b", "#a39c8e", d.tint)
material(relief=0.0025, tile_size=1.8, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.5 - 0.36 * polish + 0.12 * d.tone + 0.08 * cloud, t.height), height=0.8 * t.height + 0.08 * d.height + 0.07 * r))
