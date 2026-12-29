# Victorian hexagon wreath floor, 1.2 m across: blue hexagons in a wreath of white kites and red triangles, station hotel lobby
worn = 0.4         # how far feet have paled it
vary = 0.4         # how much one piece differs from the next
shades = ["#3f5a78", "#d8d0be", "#94452e", "#c6a673"]
pieces = [(0, 0, 0), (1, 0.2826, 0), (2, 0.5, 0), (3, 0.5, 0.2887)]
sides = [[(-1, 0, 0.21, 1)], [(-1, 0, 0.36, 1), (-0.1402, -0.9901, 0.1495, 1), (1, 0, -0.21, 1)], [(0, -1, 0.1, 1), (1, 0, -0.36, 1)], [(0.1402, 0.9901, -0.1495, 1), (0, 1, -0.1, 1)]]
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
r    = tile_random(t.id, seed=95).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=265)
walk = fbm(freq=3, octaves=8, gain=0.66, seed=819).smoothstep(0.38, 0.68)
body = t.kind_color * (0.6 + 0.8 * d.tone) * (1 + vary * (r - 0.5))
body = mix(body, "#b9b0a1", walk * worn * (0.35 + 0.6 * d.tone))
joint = mix("#59534b", "#7c766b", d.tint)
material(relief=0.003, tile_size=1.2, base=surface(albedo=mix(joint, body, t.height),
    roughness=mix(0.94, 0.7 - 0.2 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.04 * walk))
