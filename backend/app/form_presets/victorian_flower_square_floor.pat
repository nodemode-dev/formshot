# Victorian floor with tiled flowers, 1.1 m across: eight blunt petals cut from clay round a black eye, set in cream squares with chocolate corners
worn = 0.4         # how far feet have paled it
vary = 0.4         # how much one piece differs from the next
shades = ["#2b2a2b", "#94452e", "#3f5a78", "#d8d0be", "#5a3527"]
pieces = [(0, 0, 0), (1, 0.24, 0), (2, 0.1819, 0.1819), (3, 0.5, 0), (4, 0.5, 0.5), (0, 0.3958, 0.175)]
sides = [[(-1, 0, 0.1, 1), (-0.7071, -0.7071, 0.0999, 1)], [(-1, 0, 0.35, 1), (0.1819, -0.9833, 0.0224, 1), (1, 0, -0.1, 1)], [(-0.1819, 0.9833, -0.0224, 1), (-0.9923, -0.124, 0.3582, 1), (-0.7071, -0.7071, 0.3712, 1), (0.7071, 0.7071, -0.0999, 1)], [(0.7348, -0.6783, -0.1978, 1), (1, 0, -0.35, 1)], [(0.7071, 0.7071, -0.3712, 1), (-0.359, 0.9333, -0.0538, 1)], [(-0.7348, 0.6783, 0.1978, 1), (0.359, -0.9333, 0.0538, 1), (0.9923, 0.124, -0.3582, 1)]]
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
r    = tile_random(t.id, seed=87).value
d    = fine_detail(id=t.id, size=0.05, specks=0.45, pits=0.35, cracks=0.2, seed=385)
walk = fbm(freq=3, octaves=8, gain=0.66, seed=267).smoothstep(0.38, 0.68)
body = t.kind_color * (0.6 + 0.8 * d.tone) * (1 + vary * (r - 0.5))
body = mix(body, "#b9b0a1", walk * worn * (0.35 + 0.6 * d.tone))
joint = mix("#59534b", "#7c766b", d.tint)
material(relief=0.003, tile_size=1.1, base=surface(albedo=mix(joint, body, t.height),
    roughness=mix(0.94, 0.7 - 0.2 * walk + 0.1 * d.tone, t.height), height=0.8 * t.height + 0.12 * d.height + 0.06 * r - 0.04 * walk))
