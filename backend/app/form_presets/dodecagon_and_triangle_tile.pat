# Twelve-sided tile with triangles, 1.2 m across: large twelve-cornered travertine tiles, small black triangles in the gaps, honed
polish = 0.5       # how much shine is left
veins  = 0.4       # how strongly the stone is veined
shades = ["#cbb99c", "#33302e"]
pieces = [(0, 0, 0), (1, 0.5, 0.2887)]
sides = [[(-0.866, -0.5, 0.5, 1), (-1, 0, 0.5, 1)], [(0.866, 0.5, -0.5, 1)]]
@pixel(units=5, out="height id edge kind_color uv")
def lay(x, y):
    x, y = x, y * 1.039230
    i, j = floor(x), 2 * floor(y / 1.7320508)
    px, py = x - i - 0.5, y - 0.8660254 * j - 0.8660254
    if abs(px) * 0.5 + abs(py) * 0.8660254 > 0.5:
        i, j = i + (px > 0) - 0.5, j + 1 - 2 * (py < 0)
        px, py = x - i - 0.5, y - 0.8660254 * j - 0.8660254
    ax, ay = abs(px), abs(py)
    q2 = max(0, ay * 0.5 - ax * 0.8660254)
    ax, ay = ax + 1.7320508 * q2, ay - q2
    q1 = max(0, ay * 0.8660254 - ax * 0.5)
    ax, ay = ax + q1, ay - 1.7320508 * q1
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * ax + ny * ay + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, cx, cy = inside, real, c, ox, oy
    if q1 > 0:
        cx, cy = cx * 0.5 + cy * 0.8660254, cx * 0.8660254 - cy * 0.5
    if q2 > 0:
        cx, cy = cy * 0.8660254 - cx * 0.5, cx * 0.8660254 + cy * 0.5
    cx, cy = cx * (1 - 2 * (px < 0)), cy * (1 - 2 * (py < 0))
    wx, wy = i + 0.5 + cx, 0.8660254 * j + 0.8660254 + cy
    me = 1 + (round(wx * 20) + 400) % 100 + 100 * ((round(wy * 20) + 416) % 104)
    return smoothstep(e, 0.006, 0.02), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=851).value
d    = fine_detail(id=t.id, size=0.04, specks=0.35, pits=0.2, cracks=0.15, seed=301)
vein = warp(fbm(freq=6, octaves=7, gain=0.6, mode="ridged", seed=799), amount=0.05, freq=6, octaves=4, seed=818).smoothstep(0.6, 0.95)
cloud = fbm(freq=13, octaves=6, gain=0.62, seed=700)
stone = t.kind_color * (0.62 + 0.76 * d.tone) * (1 + 0.35 * (r - 0.5) + 0.5 * (cloud - 0.5))
stone = mix(stone, mix("#ece4d4", "#3a3530", r.threshold(0.75)), vein * veins * (0.3 + 0.7 * tile_random(t.id, seed=102).value))
joint = mix("#7d776b", "#a39c8e", d.tint)
material(relief=0.0025, tile_size=1.2, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.5 - 0.36 * polish + 0.12 * d.tone + 0.08 * cloud, t.height), height=0.8 * t.height + 0.08 * d.height + 0.07 * r))
