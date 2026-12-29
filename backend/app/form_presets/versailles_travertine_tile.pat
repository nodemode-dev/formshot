# Versailles pattern travertine, 2.4 m across: four sizes of tumbled travertine laid in the french pattern, soft worn edges and small open pores
polish = 0.2       # how much shine is left
veins  = 0.25       # how strongly the stone is veined
shades = ["#c9b392", "#bda482", "#d3c1a4"]
pieces = [(0, 0.5, 0.5), (1, 2, 1.5), (2, 4.5, 1), (0, 0.5, 1.5), (1, 0.5, 2.5), (2, 4.5, 3), (0, 1, 4.5), (1, 2.5, 3.5), (2, 3, 5), (0, 5, 5)]
sides = [[(0, 1, 0, 1), (-1, 0, 1, 1), (0, -1, 1, 1), (1, 0, 0, 1)], [(0, 1, 0, 1), (-1, 0, 3, 1), (0, -1, 3, 1), (1, 0, -1, 1)], [(0, 1, 0, 1), (-1, 0, 6, 1), (0, -1, 2, 1), (1, 0, -3, 1)], [(0, 1, -1, 1), (-1, 0, 1, 1), (0, -1, 2, 1), (1, 0, 0, 1)], [(0, 1, -2, 1), (-1, 0, 1, 1), (0, -1, 3, 1), (1, 0, 0, 1)], [(0, 1, -2, 1), (-1, 0, 6, 1), (0, -1, 4, 1), (1, 0, -3, 1)], [(0, 1, -3, 1), (-1, 0, 2, 1), (0, -1, 6, 1), (1, 0, 0, 1)], [(0, 1, -3, 1), (-1, 0, 3, 1), (0, -1, 4, 1), (1, 0, -2, 1)], [(0, 1, -4, 1), (-1, 0, 4, 1), (0, -1, 6, 1), (1, 0, -2, 1)], [(0, 1, -4, 1), (-1, 0, 6, 1), (0, -1, 6, 1), (1, 0, -4, 1)]]
@pixel(units=2, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x * 6, y * 6.000000
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    wx, wy = 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        qx = x - 6 * round((x - ox) / 6)
        qy = y - 6 * round((y - oy) / 6)
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * qx + ny * qy + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, wx, wy = inside, real, c, ox + x - qx, oy + y - qy
    me = 1 + (round(wx * 20) + 960) % 240 + 240 * ((round(wy * 20) + 960) % 240)
    return smoothstep(e, 0.02, 0.11), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=449).value
d    = fine_detail(id=t.id, size=0.04, specks=0.35, pits=0.2, cracks=0.15, seed=295)
vein = warp(fbm(freq=9, octaves=7, gain=0.6, mode="ridged", seed=309), amount=0.05, freq=9, octaves=4, seed=868).smoothstep(0.6, 0.95)
cloud = fbm(freq=19, octaves=6, gain=0.62, seed=890)
stone = t.kind_color * (0.62 + 0.76 * d.tone) * (1 + 0.35 * (r - 0.5) + 0.5 * (cloud - 0.5))
stone = mix(stone, mix("#e8e2d6", "#3a3530", r.threshold(0.75)), vein * veins * (0.3 + 0.7 * tile_random(t.id, seed=528).value))
joint = mix("#7d776b", "#a39c8e", d.tint)
material(relief=0.004, tile_size=2.4, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.5 - 0.36 * polish + 0.12 * d.tone + 0.08 * cloud, t.height), height=0.8 * t.height + 0.08 * d.height + 0.07 * r))
