# Victorian garden path tile, 1.4 m across: chequered fields on the slant framed by narrow white slips with black dots, front path of a london villa
worn = 0.4         # how far feet have paled it
vary = 0.4         # how much one piece differs from the next
shades = ["#2b2a2b", "#94452e", "#d8d0be", "#2b2a2b", "#c6a673", "#3f5a78"]
pieces = [(0, 0, 0), (1, 0.1458, 0.1458), (2, 0.25, 0.25), (3, 0.5, 0), (4, 0.5, 0.5), (5, 0.5, 0.5)]
sides = [[(-0.7071, -0.7071, 0.1326, 1)], [(0, 1, 0, 1), (-0.7071, -0.7071, 0.2652, 1), (0.7071, 0.7071, -0.1326, 1)], [(-0.7071, 0.7071, 0.2652, 1), (-0.7071, -0.7071, 0.4419, 1), (0.7071, 0.7071, -0.2652, 1)], [(0.7071, -0.7071, -0.2652, 1)], [(-0.7071, -0.7071, 0.5745, 1), (0.7071, 0.7071, -0.4419, 1)], [(0.7071, 0.7071, -0.5745, 1)]]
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
    return smoothstep(e, 0.005, 0.018), me, e, shades[k], (x - wx, y - wy)
t    = lay()
r    = tile_random(t.id, seed=416).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=394)
walk = fbm(freq=3, octaves=8, gain=0.66, seed=596).smoothstep(0.38, 0.68)
body = t.kind_color * (0.6 + 0.8 * d.tone) * (1 + vary * (r - 0.5))
body = mix(body, "#b9b0a1", walk * worn * (0.35 + 0.6 * d.tone))
joint = mix("#59534b", "#7c766b", d.tint)
material(relief=0.003, tile_size=1.4, base=surface(albedo=mix(joint, body, t.height),
    roughness=mix(0.94, 0.7 - 0.2 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.04 * walk))
