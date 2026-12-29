# Opus sectile floor of cut marble, 2.4 m across: porphyry lozenges framed in white and green marble squares with grey and yellow insets, roman basilica floor
polish = 0.7       # how much shine is left
veins  = 0.55       # how strongly the stone is veined
shades = ["#d8d2c4", "#6d2f34", "#3f5f4c", "#c79a4b", "#8f9396", "#2f2d2e"]
pieces = [(1, 0, 0), (0, 0, 0), (2, 0.2288, 0.2288), (3, 0.3458, 0), (0, 0.4375, 0), (4, 0.5, 0.5)]
sides = [[(-0.7071, -0.7071, 0.1591, 1)], [(-0.7071, -0.7071, 0.2033, 1), (0.7071, 0.7071, -0.1591, 1)], [(-0.7071, 0.7071, 0.2033, 1), (-1, 0, 0.375, 1), (0.7071, 0.7071, -0.2033, 1)], [(-1, 0, 0.375, 1), (0.7071, -0.7071, -0.2033, 1)], [(-1, 0, 0.5, 1), (0, -1, 0.375, 1), (1, 0, -0.375, 1)], [(0, 1, -0.375, 1)]]
@pixel(units=3, out="height id edge kind_color uv")
def lay(x, y):
    i, j = floor(x), floor(y)
    px, py = x - i - 0.5, y - j - 0.5
    ax, ay = abs(px), abs(py)
    turn = ay > ax
    if turn:
        ax, ay = ay, ax
    most, e, k, cx, cy = -9, 0, 0, 0, 0
    for m, (c, ox, oy) in enumerate(pieces):
        inside, real = 9, 9
        for nx, ny, off, joint in sides[m]:
            d = nx * ax + ny * ay + off
            inside = min(inside, d)
            real = min(real, d + 9 * (1 - joint))
        if inside > most:
            most, e, k, cx, cy = inside, real, c, ox, oy
    if turn:
        cx, cy = cy, cx
    cx, cy = cx * (1 - 2 * (px < 0)), cy * (1 - 2 * (py < 0))
    wx, wy = i + 0.5 + cx, j + 0.5 + cy
    me = 1 + (round(wx * 20) + 240) % 60 + 60 * ((round(wy * 20) + 240) % 60)
    return smoothstep(e, 0.003, 0.011), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=626).value
d    = fine_detail(id=t.id, size=0.04, specks=0.35, pits=0.2, cracks=0.15, seed=264)
vein = warp(fbm(freq=6, octaves=7, gain=0.6, mode="ridged", seed=502), amount=0.05, freq=6, octaves=4, seed=563).smoothstep(0.6, 0.95)
cloud = fbm(freq=13, octaves=6, gain=0.62, seed=601)
stone = t.kind_color * (0.62 + 0.76 * d.tone) * (1 + 0.35 * (r - 0.5) + 0.5 * (cloud - 0.5))
stone = mix(stone, mix("#e8e2d6", "#3a3530", r.threshold(0.75)), vein * veins * (0.3 + 0.7 * tile_random(t.id, seed=47).value))
joint = mix("#7d776b", "#a39c8e", d.tint)
material(relief=0.0025, tile_size=2.4, base=surface(albedo=mix(joint, stone, t.height),
    roughness=mix(0.92, 0.5 - 0.36 * polish + 0.12 * d.tone + 0.08 * cloud, t.height), height=0.8 * t.height + 0.08 * d.height + 0.07 * r))
